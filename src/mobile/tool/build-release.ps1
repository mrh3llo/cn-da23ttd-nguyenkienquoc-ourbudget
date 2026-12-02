<#
Builds the signed OurBudget release APK using config/production.json.
Run from anywhere:  powershell -ExecutionPolicy Bypass -File .\tool\build-release.ps1
#>
[CmdletBinding()]
param()

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

$ProjectRoot = Split-Path -Parent $PSScriptRoot
$ConfigPath = Join-Path $ProjectRoot 'config\production.json'
$PubspecPath = Join-Path $ProjectRoot 'pubspec.yaml'
$LocalPropertiesPath = Join-Path $ProjectRoot 'android\local.properties'
$ApkPath = Join-Path $ProjectRoot 'build\app\outputs\flutter-apk\app-release.apk'

function Fail([string]$Message) {
    throw "OurBudget release build: $Message"
}

# --- Environment -----------------------------------------------------------

if (-not (Test-Path -LiteralPath $LocalPropertiesPath)) {
    Fail "missing android/local.properties. Open the project in Android Studio once so Flutter generates it."
}

$localProperties = @{}
Get-Content -LiteralPath $LocalPropertiesPath | ForEach-Object {
    if ($_ -match '^\s*([^#=]+?)\s*=\s*(.*)$') {
        # Java properties escape backslashes and the drive colon.
        $localProperties[$matches[1]] = $matches[2] -replace '\\\\', '\' -replace '\\:', ':'
    }
}

$flutterSdk = $localProperties['flutter.sdk']
$Flutter = if ($flutterSdk) { Join-Path $flutterSdk 'bin\flutter.bat' } else { '' }
if (-not (Test-Path -LiteralPath $Flutter)) {
    $Flutter = (Get-Command flutter.bat -ErrorAction SilentlyContinue).Source
}
if (-not $Flutter) {
    Fail "flutter.bat not found. Set flutter.sdk in android/local.properties or add Flutter to PATH."
}

if (-not $env:ANDROID_HOME -and $localProperties['sdk.dir']) {
    $env:ANDROID_HOME = $localProperties['sdk.dir']
}
if (-not $env:ANDROID_HOME) {
    Fail "ANDROID_HOME is not set and android/local.properties has no sdk.dir."
}
$env:ANDROID_SDK_ROOT = $env:ANDROID_HOME

if (-not $env:JAVA_HOME -or -not (Test-Path -LiteralPath (Join-Path $env:JAVA_HOME 'bin\java.exe'))) {
    $jbr = @(
        (Join-Path $env:ProgramFiles 'Android\Android Studio\jbr'),
        (Join-Path ${env:ProgramFiles(x86)} 'Android\Android Studio\jbr')
    ) | Where-Object { Test-Path -LiteralPath (Join-Path $_ 'bin\java.exe') } | Select-Object -First 1
    if (-not $jbr) {
        Fail "JAVA_HOME is not set. Point it at Android Studio's JBR, e.g. E:\app\android-studio\jbr."
    }
    $env:JAVA_HOME = $jbr
}

if (-not $env:PUB_CACHE) {
    $env:PUB_CACHE = "$($ProjectRoot.Substring(0, 2))\.pub-cache"
    New-Item -ItemType Directory -Force -Path $env:PUB_CACHE | Out-Null
}

$env:PATH = "$env:JAVA_HOME\bin;$env:ANDROID_HOME\platform-tools;$env:PATH"
Set-Location -LiteralPath $ProjectRoot

# --- Version from pubspec.yaml ---------------------------------------------

$pubspec = Get-Content -Raw -LiteralPath $PubspecPath
if ($pubspec -notmatch '(?m)^version:\s*(\S+)') {
    Fail "cannot read version from pubspec.yaml."
}
$version = $Matches[1]
$versionName, $versionCode = $version.Split('+')
if (-not $versionCode) { $versionCode = '1' }
if ($versionCode -notmatch '^\d+$') {
    Fail "pubspec.yaml version '$version' must use <name>+<integer build number>."
}

# --- Production config -----------------------------------------------------

if (-not (Test-Path -LiteralPath $ConfigPath)) {
    Fail "missing config/production.json. Copy config/production.example.json and fill in the real values."
}

try {
    $config = Get-Content -Raw -LiteralPath $ConfigPath | ConvertFrom-Json
} catch {
    Fail "config/production.json is not valid JSON: $($_.Exception.Message)"
}

$allowedKeys = @('API_BASE_URL', 'SUPABASE_URL', 'SUPABASE_PUBLISHABLE_KEY')
$presentKeys = @($config.PSObject.Properties.Name)
$missingKeys = $allowedKeys | Where-Object { $presentKeys -notcontains $_ }
$unknownKeys = $presentKeys | Where-Object { $allowedKeys -notcontains $_ }
if ($missingKeys) { Fail "config/production.json is missing: $($missingKeys -join ', ')." }
if ($unknownKeys) { Fail "config/production.json has unknown keys: $($unknownKeys -join ', ')." }

foreach ($key in $allowedKeys) {
    $value = [string]$config.$key
    if ([string]::IsNullOrWhiteSpace($value)) { Fail "$key is empty." }
    if ($value -match '(?i)<[^>]+>|your[-_]|changeme|placeholder|example\.(com|org|net)|xxx') {
        Fail "$key still contains a placeholder value."
    }
}

$apiUri = $null
if (-not [Uri]::TryCreate([string]$config.API_BASE_URL, [UriKind]::Absolute, [ref]$apiUri) -or
    $apiUri.Scheme -ne 'https' -or
    [string]::IsNullOrWhiteSpace($apiUri.Host) -or
    $apiUri.UserInfo -ne '' -or
    $apiUri.Query -ne '' -or
    $apiUri.Fragment -ne '' -or
    $apiUri.AbsolutePath -notin @('', '/')) {
    Fail "API_BASE_URL must be an HTTPS origin without path, query, fragment or credentials."
}
$apiHost = $apiUri.Host.ToLowerInvariant().TrimEnd('.')
if ($apiHost -in @('localhost', '10.0.2.2', '10.0.3.2', '0.0.0.0') -or
    $apiHost.StartsWith('127.') -or $apiHost.EndsWith('.localhost') -or $apiHost.EndsWith('.supabase.co')) {
    Fail "API_BASE_URL must point at the PHP backend, not localhost or Supabase."
}

$supabaseUri = $null
if (-not [Uri]::TryCreate([string]$config.SUPABASE_URL, [UriKind]::Absolute, [ref]$supabaseUri) -or
    $supabaseUri.Scheme -ne 'https' -or
    [string]::IsNullOrWhiteSpace($supabaseUri.Host)) {
    Fail "SUPABASE_URL must be an HTTPS URL."
}

$publishableKey = [string]$config.SUPABASE_PUBLISHABLE_KEY
if ($publishableKey.StartsWith('sb_secret_') -or
    $publishableKey -match 'service_role' -or
    -not ($publishableKey.StartsWith('sb_publishable_') -or $publishableKey.StartsWith('eyJ'))) {
    Fail "SUPABASE_PUBLISHABLE_KEY must be a publishable (sb_publishable_) or legacy anon key, never a secret/service_role key."
}

Write-Host "Building OurBudget $versionName ($versionCode)"
Write-Host "  API      : $($config.API_BASE_URL)"
Write-Host "  Supabase : $($config.SUPABASE_URL)"
Write-Host "  Flutter  : $Flutter"
Write-Host "  JDK      : $env:JAVA_HOME"

# --- Build -----------------------------------------------------------------

& $Flutter pub get
if ($LASTEXITCODE -ne 0) { Fail "flutter pub get failed." }

& $Flutter build apk --release "--dart-define-from-file=$ConfigPath"
if ($LASTEXITCODE -ne 0) { Fail "flutter build apk failed." }

if (-not (Test-Path -LiteralPath $ApkPath)) {
    Fail "APK not found at $ApkPath."
}

# --- Verify ----------------------------------------------------------------

$buildTools = Get-ChildItem -LiteralPath (Join-Path $env:ANDROID_HOME 'build-tools') -Directory |
    Where-Object { $_.Name -match '^\d+(\.\d+)*$' } |
    Sort-Object { [version]$_.Name } -Descending | Select-Object -First 1
if (-not $buildTools) { Fail "no Android build-tools installed under $env:ANDROID_HOME." }
$apksigner = Join-Path $buildTools.FullName 'apksigner.bat'
$aapt2 = Join-Path $buildTools.FullName 'aapt2.exe'

# Java 25 prints a native-access warning to stderr; keep it from stopping the script.
$ErrorActionPreference = 'Continue'
$signature = & $apksigner verify --verbose --print-certs $ApkPath 2>&1
$signerExit = $LASTEXITCODE
$ErrorActionPreference = 'Stop'
if ($signerExit -ne 0 -or ($signature -join "`n") -notmatch 'Verifies') {
    Fail "apksigner could not verify the APK.`n$($signature -join "`n")"
}
$signatureText = $signature -join "`n"
if ($signatureText -match 'CN=Android Debug') {
    Fail "APK is signed with the debug key; check android/key.properties and the release keystore."
}

if (Test-Path -LiteralPath $aapt2) {
    $ErrorActionPreference = 'Continue'
    $badging = & $aapt2 dump badging $ApkPath 2>&1
    $badgingExit = $LASTEXITCODE
    $ErrorActionPreference = 'Stop'
    if ($badgingExit -ne 0 -or
        ($badging -join "`n") -notmatch "versionCode='$versionCode'" -or
        ($badging -join "`n") -notmatch "versionName='$([regex]::Escape($versionName))'") {
        Fail "built APK version does not match pubspec.yaml ($version)."
    }
}

$certDigest = [regex]::Match($signatureText, 'certificate SHA-256 digest:\s*([0-9a-fA-F]+)').Groups[1].Value
$apkHash = (Get-FileHash -LiteralPath $ApkPath -Algorithm SHA256).Hash
$apk = Get-Item -LiteralPath $ApkPath

Write-Host ''
Write-Host "Built and verified: $($apk.FullName)"
Write-Host "  Version : $versionName ($versionCode)"
Write-Host "  Size    : $($apk.Length) bytes"
Write-Host "  SHA-256 : $apkHash"
Write-Host "  Cert    : $certDigest"
