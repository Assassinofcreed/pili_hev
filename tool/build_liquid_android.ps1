[CmdletBinding()]
param(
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

Push-Location $repoRoot
try {
    & $dartExecutable $flutterTools build apk `
        --release `
        --target-platform android-arm64 `
        --split-per-abi `
        --no-pub `
        --dart-define=pili.liquid=true `
        --android-project-arg liquid=1 `
        --android-project-arg kotlin.incremental=false `
        @FlutterArguments
    if ($LASTEXITCODE -ne 0) {
        throw "PiliPlus Liquid build failed with exit code $LASTEXITCODE."
    }
} finally {
    Pop-Location
}
