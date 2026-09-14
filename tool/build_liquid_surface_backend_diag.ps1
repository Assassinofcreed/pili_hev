[CmdletBinding()]
param(
    [ValidateSet('surface-texture-animated', 'surface-producer-animated')]
    [string] $Variant = 'surface-texture-animated',

    [Parameter(ValueFromRemainingArguments = $true)]
    [string[]] $FlutterArguments
)

$ErrorActionPreference = 'Stop'

$repoRoot = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$flutterRoot = if ($env:FLUTTER_ROOT) {
    $env:FLUTTER_ROOT
} else {
    'D:\SDK\flutter-3.47.2'
}
$dartExecutable = Join-Path $flutterRoot 'bin\cache\dart-sdk\bin\dart.exe'
$flutterTools = Join-Path $flutterRoot 'packages\flutter_tools\bin\flutter_tools.dart'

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

$backend = if ($Variant -eq 'surface-producer-animated') {
    'surface-producer'
} else {
    'surface-texture'
}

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
    "--dart-define=pili.playbackPerf.variant=$Variant",
    '--dart-define=pili.playbackPerf.initialVideoMode=texture-frame-reuse',
    '--dart-define=pili.playbackPerf.fullscreenTextureOverlay=true',
    '--dart-define=pili.fullscreenSurfaceBackendDiag=true',
    "--dart-define=pili.androidVideoOutputBackend=$backend",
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
        throw "PiliPlus Liquid Surface backend diagnostic build failed with exit code $LASTEXITCODE."
    }

    $sourceApk = Join-Path $repoRoot 'build\app\outputs\flutter-apk\app-arm64-v8a-release.apk'
    if (-not (Test-Path -LiteralPath $sourceApk)) {
        throw "Expected ARM64 release APK was not created at '$sourceApk'."
    }
    $artifactApk = Join-Path $repoRoot "build\app\outputs\flutter-apk\PiliPlus-Liquid-$Variant-arm64-v8a.apk"
    Copy-Item -LiteralPath $sourceApk -Destination $artifactApk -Force
    Write-Output "Surface backend diagnostic artifact: $artifactApk"
} finally {
    Pop-Location
}
