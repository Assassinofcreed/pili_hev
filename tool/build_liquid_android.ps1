[CmdletBinding()]
param(
    [Parameter(ValueFromRemainingArguments = $true)]
    [string[]] $FlutterArguments
)

$ErrorActionPreference = 'Stop'

$protectedArgumentPatterns = @(
    '^--(?:debug|profile|release)$',
    '^--target-platform(?:=|$)',
    '^--android-project-arg(?:=|$)',
    '^--dart-define-from-file(?:=|$)',
    '^--(?:enable|no-enable)-impeller$',
    '^--enable-software-rendering$',
    'pili\.liquid',
    'pili\.playbackPerf(?:\.|=)',
    'pili\.fullscreen.*(?:Diag|Mode)',
    'pili\.rendererDiag',
    'pili\.androidVideoOutputBackend',
    'piliRendererDiag',
    'ImpellerBackend',
    '(?:^|[=])liquid=1$'
)
foreach ($argument in $FlutterArguments) {
    foreach ($pattern in $protectedArgumentPatterns) {
        if ($argument -match $pattern) {
            throw "Flutter argument '$argument' overrides a formal Liquid Release invariant."
        }
    }
}

$repoRoot = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$flutterRoot = if ($env:FLUTTER_ROOT) {
    $env:FLUTTER_ROOT
} else {
    'D:\SDK\flutter-3.50.4'
}
$dartExecutable = Join-Path $flutterRoot 'bin\cache\dart-sdk\bin\dart.exe'
$flutterTools = Join-Path $flutterRoot 'bin\cache\flutter_tools.snapshot'
$engineVersionFile = Join-Path $flutterRoot 'bin\internal\engine.version'

if (-not (Test-Path -LiteralPath $dartExecutable) -or
    -not (Test-Path -LiteralPath $flutterTools)) {
    throw "Flutter 3.50.4 was not found at '$flutterRoot'. Set FLUTTER_ROOT to the exact SDK path."
}

$env:FLUTTER_ROOT = $flutterRoot
if (-not $env:PUB_CACHE) {
    $env:PUB_CACHE = 'D:\SDK\p50cache'
}
if (-not $env:JAVA_HOME -and (Test-Path -LiteralPath 'D:\SDK\microsoft-jdk-21.0.12')) {
    $env:JAVA_HOME = 'D:\SDK\microsoft-jdk-21.0.12'
}

$pubspec = Get-Content -Raw -LiteralPath (Join-Path $repoRoot 'pubspec.yaml')
if ($pubspec -notmatch '(?m)^version:\s*([0-9]+(?:\.[0-9]+)*)') {
    throw 'The base version was not found in pubspec.yaml.'
}
$baseVersion = $matches[1]
$commitHash = (& git -C $repoRoot rev-parse HEAD).Trim()
if ($LASTEXITCODE -ne 0 -or $commitHash.Length -lt 9) {
    throw 'The current Git commit could not be resolved.'
}
$shortCommitHash = $commitHash.Substring(0, 9)
$versionCode = [int]((& git -C $repoRoot rev-list --count HEAD).Trim())
if ($LASTEXITCODE -ne 0 -or $versionCode -le 0) {
    throw 'The current Git commit count could not be resolved.'
}
$versionName = "$baseVersion-$shortCommitHash"
$artifactVersion = "$versionName+$versionCode"
$buildTime = [int]([DateTimeOffset]::Now.ToUnixTimeSeconds())
$releaseMetadataFile = Join-Path $repoRoot 'pili_release.json'
@{
    'pili.name' = $versionName
    'pili.code' = $versionCode
    'pili.hash' = $commitHash
    'pili.time' = $buildTime
} | ConvertTo-Json -Compress | Set-Content -LiteralPath $releaseMetadataFile -Encoding utf8

Push-Location $repoRoot
try {
    $buildArguments = @(
        'build',
        'apk',
        '--release',
        '--target-platform',
        'android-arm64',
        '--split-per-abi',
        '--no-pub',
        "--build-name=$versionName",
        "--build-number=$versionCode",
        "--dart-define-from-file=$releaseMetadataFile",
        '--dart-define=pili.liquid=true',
        '--android-project-arg',
        'liquid=1',
        '--android-project-arg',
        'kotlin.incremental=false'
    )
    if ($FlutterArguments) {
        $buildArguments += $FlutterArguments
    }

    & $dartExecutable $flutterTools @buildArguments
    if ($LASTEXITCODE -ne 0) {
        throw "PiliPlus Liquid build failed with exit code $LASTEXITCODE."
    }

    $outputDirectory = Join-Path $repoRoot 'build\app\outputs\flutter-apk'
    $sourceApk = Join-Path $outputDirectory 'app-arm64-v8a-release.apk'
    if (-not (Test-Path -LiteralPath $sourceApk)) {
        throw "Expected ARM64 Release APK was not created at '$sourceApk'."
    }
    $artifactName = "PiliPlus_android_${artifactVersion}_arm64-v8a.apk"
    $artifactApk = Join-Path $outputDirectory $artifactName
    Copy-Item -LiteralPath $sourceApk -Destination $artifactApk -Force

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
    $nativeCodeLine = $badging | Where-Object { $_ -match "^native-code:" } | Select-Object -First 1
    if ($packageLine -notmatch "name='com\.example\.piliplus'") {
        throw "Unexpected formal application ID: $packageLine"
    }
    if ($packageLine -notmatch "versionCode='$versionCode'") {
        throw "Unexpected formal Liquid version code: $packageLine"
    }
    if ($packageLine -notmatch "versionName='$([regex]::Escape($versionName))'") {
        throw "Unexpected formal Liquid version name: $packageLine"
    }
    if ($nativeCodeLine -ne "native-code: 'arm64-v8a'") {
        throw "Unexpected formal Liquid native architectures: $nativeCodeLine"
    }

    $manifestTree = & $aapt2 dump xmltree $artifactApk --file AndroidManifest.xml
    if ($LASTEXITCODE -ne 0) {
        throw "aapt2 failed to inspect the merged manifest in '$artifactApk'."
    }
    $manifestText = $manifestTree -join "`n"
    if ($manifestText -notmatch 'io\.flutter\.embedding\.android\.EnableImpeller[\s\S]*?value[^\n]*=true') {
        throw 'The formal Liquid manifest does not explicitly enable Impeller.'
    }
    if ($manifestText -match 'io\.flutter\.embedding\.android\.ImpellerBackend') {
        throw 'The formal Liquid manifest unexpectedly forces an Impeller backend.'
    }
    if ($manifestText -match 'debuggable[^\n]*=true') {
        throw 'The formal Liquid artifact is unexpectedly debuggable.'
    }

    $signatureReport = & $apksigner verify --verbose --print-certs $artifactApk
    if ($LASTEXITCODE -ne 0) {
        throw "APK signature verification failed for '$artifactApk'."
    }
    $v2Line = $signatureReport |
        Where-Object { $_ -match '^Verified using v2 scheme .*: true$' } |
        Select-Object -First 1
    $certificateLine = $signatureReport |
        Where-Object { $_ -match '^(?:Signer #1|V2 Signer): certificate SHA-256 digest:' } |
        Select-Object -First 1
    if (-not $v2Line -or -not $certificateLine) {
        throw "The V2 signature or signer certificate was not reported for '$artifactApk'."
    }
    $certificateDigest = ($certificateLine -replace '^(?:Signer #1|V2 Signer): certificate SHA-256 digest:\s*', '').Trim().ToLowerInvariant()
    $expectedCertificateSha256 = '5130f087baccc61838d5efa4c8cc302da1d71dc6fbc56514854044810c510815'
    if ($certificateDigest -ne $expectedCertificateSha256) {
        throw "Unexpected formal Liquid signing certificate: $certificateDigest"
    }

    $engineVersion = if (Test-Path -LiteralPath $engineVersionFile) {
        (Get-Content -Raw -LiteralPath $engineVersionFile).Trim()
    } else {
        'unknown'
    }
    $hash = (Get-FileHash -LiteralPath $artifactApk -Algorithm SHA256).Hash
    $metadataFile = "$artifactApk.txt"
    @(
        "artifact=$artifactApk"
        "artifactName=$artifactName"
        "sha256=$hash"
        "flutterRoot=$flutterRoot"
        "engineVersion=$engineVersion"
        "baseVersion=$baseVersion"
        "versionName=$versionName"
        "versionCode=$versionCode"
        "commitHash=$commitHash"
        "releaseMetadata=$releaseMetadataFile"
        'applicationId=com.example.piliplus'
        "certificateSha256=$certificateDigest"
        'signatureSchemeV2=true'
        'buildMode=release'
        'targetPlatform=android-arm64'
        'liquid=1'
        'impellerEnabled=true'
        'impellerBackendOverride=none'
        'androidVideoOutputBackend=surface-texture-default'
        'videoDrawStrategy=production-policy'
        'diagnosticDefines=none'
    ) | Set-Content -LiteralPath $metadataFile -Encoding utf8

    Write-Output "Formal Liquid artifact: $artifactApk"
    Write-Output "Formal Liquid metadata: $metadataFile"
    Write-Output "SHA-256: $hash"
    Write-Output $v2Line
    Write-Output $certificateLine
    Write-Output "Flutter engine: $engineVersion"
} finally {
    Pop-Location
}
