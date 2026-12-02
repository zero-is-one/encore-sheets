# One-time Android SDK setup for this machine.
# Prereqs (installed once per machine): Microsoft OpenJDK 17, Android
# command-line tools at $env:ANDROID_HOME\cmdline-tools\latest. See OLD.md (Machine setup).
# Accepting the SDK licenses is interactive and must be done by a person.

$ErrorActionPreference = 'Stop'

$env:JAVA_HOME = [Environment]::GetEnvironmentVariable('JAVA_HOME', 'User')
$sdk = [Environment]::GetEnvironmentVariable('ANDROID_HOME', 'User')
if (-not $env:JAVA_HOME -or -not $sdk) { throw 'JAVA_HOME and ANDROID_HOME must be set (user scope).' }
$env:Path = "$env:JAVA_HOME\bin;$env:Path"

# cmdline-tools 23+ ships the new Android CLI (`android sdk ...`), which replaces
# sdkmanager and uses `name/version` package paths instead of `name;version`.
$android = Join-Path $sdk 'cmdline-tools\latest\bin\android.exe'
if (-not (Test-Path $android)) { throw "Android CLI not found at $android" }

# Versions match what the pinned Flutter (see .fvmrc) expects:
# compileSdk/targetSdk 36 and its default NDK.
$packages = @(
  'platform-tools',
  'platforms/android-36',
  'build-tools/36.0.0',
  'ndk/28.2.13676358'
)
Write-Host "Installing: $($packages -join ', ')" -ForegroundColor Cyan
& $android --no-metrics sdk "--sdk=$sdk" install @packages
if ($LASTEXITCODE -ne 0) { throw 'Android SDK install failed.' }

Write-Host 'Android SDK setup done.' -ForegroundColor Green
