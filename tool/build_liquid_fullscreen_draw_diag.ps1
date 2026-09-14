[CmdletBinding()]
param(
    [ValidateSet('filtered-overlay-only', 'filtered-all-states')]
    [string] $Mode,

    [Parameter(ValueFromRemainingArguments = $true)]
    [string[]] $FlutterArguments
)

$ErrorActionPreference = 'Stop'

if (-not $Mode) {
    throw 'Specify -Mode filtered-overlay-only or -Mode filtered-all-states.'
}

$protectedArgumentPatterns = @(
    '^--(?:debug|profile|release)$',
    '^--target-platform(?:=|$)',
    '^--android-project-arg(?:=|$)',
    'pili\.fullscreenDrawDiag',
    'pili\.fullscreenDrawMode',
    'pili\.fullscreenScaleDiag',
    'pili\.fullscreenScaleMode',
    'pili\.androidVideoOutputBackend',
    'pili\.rendererDiag',
    'pili\.fullscreenSurfaceBackendDiag',
    'pili\.playbackPerf(?:\.|=)',
    'pili\.liquid',
    'piliRendererDiag',
    '(?:^|[=])liquid=1$'
)
foreach ($argument in $FlutterArguments) {
    foreach ($pattern in $protectedArgumentPatterns) {
        if ($argument -match $pattern) {
            throw "Flutter argument '$argument' overrides a fullscreen draw diagnostic invariant."
        }
    }
}

$repoRoot = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$flutterRoot = if ($env:FLUTTER_ROOT) {
    $env:FLUTTER_ROOT
} else {
    'D:\SDK\flutter-3.47.2'
}
$dartExecutable = Join-Path $flutterRoot 'bin\cache\dart-sdk\bin\dart.exe'
$flutterTools = Join-Path $flutterRoot 'packages\flutter_tools\bin\flutter_tools.dart'
$engineVersionFile = Join-Path $flutterRoot 'bin\internal\engine.version'

if (-not (Test-Path -LiteralPath $dartExecutable) -or
    -not (Test-Path -LiteralPath $flutterTools)) {
    throw "Flutter 3.47.2 was not found at '$flutterRoot'. Set FLUTTER_ROOT to the exact SDK path."
}

$env:FLUTTER_ROOT = $flutterRoot
if (-not $env:PUB_CACHE) {
    $env:PUB_CACHE = 'D:\SDK\p47cache'
}
if (-not $env:JAVA_HOME -and (Test-Path -LiteralPath 'D:\SDK\microsoft-jdk-21.0.12')) {
    $env:JAVA_HOME = 'D:\SDK\microsoft-jdk-21.0.12'
}

$variant = "$Mode-release"
$buildArguments = @(
    'build',
    'apk',
    '--release',
    '--target-platform',
    'android-arm64',
    '--split-per-abi',
    '--no-pub',
    '--dart-define=pili.liquid=true',
    '--dart-define=pili.playbackPerf=true',
    "--dart-define=pili.playbackPerf.variant=$variant",
    '--dart-define=pili.playbackPerf.initialVideoMode=texture-frame-reuse',
    '--dart-define=pili.playbackPerf.fullscreenTextureOverlay=true',
    '--dart-define=pili.androidVideoOutputBackend=surface-texture',
    '--dart-define=pili.fullscreenDrawDiag=true',
    "--dart-define=pili.fullscreenDrawMode=$Mode",
    '--android-project-arg',
    'liquid=1',
    '--android-project-arg',
    'kotlin.incremental=false'
)
if ($FlutterArguments) {
    $buildArguments += $FlutterArguments
}

Push-Location $repoRoot
try {
    & $dartExecutable $flutterTools @buildArguments
    if ($LASTEXITCODE -ne 0) {
        throw "PiliPlus Liquid $Mode fullscreen draw diagnostic build failed with exit code $LASTEXITCODE."
    }

    $outputDirectory = Join-Path $repoRoot 'build\app\outputs\flutter-apk'
    $sourceApk = Join-Path $outputDirectory 'app-arm64-v8a-release.apk'
    if (-not (Test-Path -LiteralPath $sourceApk)) {
        throw "Expected ARM64 Release APK was not created at '$sourceApk'."
    }
    $artifactApk = Join-Path $outputDirectory "PiliPlus-Liquid-$variant-arm64-v8a.apk"
    Copy-Item -LiteralPath $sourceApk -Destination $artifactApk -Force

    $engineVersion = if (Test-Path -LiteralPath $engineVersionFile) {
        (Get-Content -Raw -LiteralPath $engineVersionFile).Trim()
    } else {
        'unknown'
    }
    $hash = (Get-FileHash -LiteralPath $artifactApk -Algorithm SHA256).Hash
    $localProperties = Join-Path $repoRoot 'android\local.properties'
    $androidSdkRoot = if ($env:ANDROID_SDK_ROOT) {
        $env:ANDROID_SDK_ROOT
    } elseif (Test-Path -LiteralPath $localProperties) {
        $sdkLine = Get-Content -LiteralPath $localProperties |
            Where-Object { $_ -match '^sdk\.dir=' } |
            Select-Object -First 1
        if ($sdkLine) {
            ($sdkLine -replace '^sdk\.dir=', '') -replace '\\\\', '\'
        }
    }
    if (-not $androidSdkRoot) {
        throw 'Android SDK root was not found in ANDROID_SDK_ROOT or android/local.properties.'
    }
    $buildToolsRoot = Join-Path $androidSdkRoot 'build-tools'
    $apksigner = Get-ChildItem -LiteralPath $buildToolsRoot -Filter 'apksigner.bat' -Recurse |
        Sort-Object FullName -Descending |
        Select-Object -First 1 -ExpandProperty FullName
    $aapt2 = Get-ChildItem -LiteralPath $buildToolsRoot -Filter 'aapt2.exe' -Recurse |
        Sort-Object FullName -Descending |
        Select-Object -First 1 -ExpandProperty FullName
    if (-not $apksigner -or -not $aapt2) {
        throw "Android build tools were not found below '$buildToolsRoot'."
    }

    $badging = & $aapt2 dump badging $artifactApk
    if ($LASTEXITCODE -ne 0) {
        throw "aapt2 failed to inspect '$artifactApk'."
    }
    $packageLine = $badging | Where-Object { $_ -match "^package: name='" } | Select-Object -First 1
    if ($packageLine -notmatch "name='com\.example\.piliplus\.liquid'") {
        throw "Unexpected diagnostic application ID: $packageLine"
    }

    $signatureReport = & $apksigner verify --verbose --print-certs $artifactApk
    if ($LASTEXITCODE -ne 0) {
        throw "APK signature verification failed for '$artifactApk'."
    }
    $certificateLine = $signatureReport |
        Where-Object {
            $_ -match '^(?:Signer #1|V2 Signer): certificate SHA-256 digest:'
        } |
        Select-Object -First 1
    if (-not $certificateLine) {
        throw "APK signature certificate digest was not reported for '$artifactApk'."
    }

    $metadataFile = "$artifactApk.txt"
    @(
        "artifact=$artifactApk"
        "sha256=$hash"
        "flutterRoot=$flutterRoot"
        "engineVersion=$engineVersion"
        'applicationId=com.example.piliplus.liquid'
        ($certificateLine -replace '^(?:Signer #1|V2 Signer): certificate SHA-256 digest:\s*', 'certificateSha256=')
        'buildMode=release'
        'targetPlatform=android-arm64'
        'liquid=1'
        'expectedRenderer=vulkan'
        'rendererRuntimeVerificationRequired=true'
        'androidVideoOutputBackend=surface-texture'
        'fullscreenTextureOverlay=true'
        'initialVideoMode=texture-frame-reuse'
        'fullscreenDrawDiag=true'
        "fullscreenDrawMode=$Mode"
    ) | Set-Content -LiteralPath $metadataFile -Encoding utf8

    Write-Output "Fullscreen draw diagnostic artifact: $artifactApk"
    Write-Output "Fullscreen draw diagnostic metadata: $metadataFile"
    Write-Output "SHA-256: $hash"
    Write-Output $certificateLine
    Write-Output "Flutter engine: $engineVersion"
    Write-Output 'Renderer expectation: Vulkan (runtime verification still required)'
} finally {
    Pop-Location
}
