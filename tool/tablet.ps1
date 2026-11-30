<#
.SYNOPSIS
  Build, install, launch and screenshot this checkout's app on the USB test tablet.

.DESCRIPTION
  Each checkout/worktree installs its own copy of the debug app, keyed by a
  "slot" (default: the current git branch), so several sessions can share one
  tablet without overwriting each other. The tablet shows it as "Encore (<slot>)".

.EXAMPLE
  .\tool\tablet.ps1                  # build + install + launch + screenshot
  .\tool\tablet.ps1 -Screenshot      # screenshot only (app already running)
  .\tool\tablet.ps1 -Run             # interactive `flutter run` with hot reload (for humans)
  .\tool\tablet.ps1 -Slot reader-ui  # override the slot name
#>
[CmdletBinding()]
param(
  [string]$Slot,
  [string]$Device = $env:ENCORE_TABLET,
  [switch]$Screenshot,
  [switch]$Run,
  [int]$SettleSeconds = 4
)

$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
Set-Location $root

# --- Tooling: make machine-level installs visible even in shells started before they existed.
$sdk = $env:ANDROID_HOME
if (-not $sdk) { $sdk = [Environment]::GetEnvironmentVariable('ANDROID_HOME', 'User') }
if (-not $sdk) { throw 'ANDROID_HOME is not set. See CLAUDE.md > Machine setup.' }
$env:ANDROID_HOME = $sdk
$jdk = $env:JAVA_HOME
if (-not $jdk) { $jdk = [Environment]::GetEnvironmentVariable('JAVA_HOME', 'User') }
if ($jdk) { $env:JAVA_HOME = $jdk; $env:Path = "$jdk\bin;$env:Path" }
$env:Path = "$sdk\platform-tools;$env:LOCALAPPDATA\Programs\fvm;$env:Path"
foreach ($cmd in 'adb', 'fvm') {
  if (-not (Get-Command $cmd -ErrorAction SilentlyContinue)) { throw "$cmd not found. See CLAUDE.md > Machine setup." }
}

# --- Slot: one installed app per checkout.
if (-not $Slot) {
  try { $Slot = (git branch --show-current 2>$null) } catch { $Slot = $null }
  if (-not $Slot) { $Slot = Split-Path -Leaf $root }  # detached HEAD or no git
}
$slotId = ($Slot.ToLower() -replace '[^a-z0-9]', '_').Trim('_')
if (-not $slotId) { $slotId = 'dev' }
$env:ENCORE_DEV_SLOT = $slotId
$package = "com.encoresheets.encore_sheets.dev.$slotId"

# --- Device: ENCORE_TABLET serial, else the only attached device.
if (-not $Device) {
  $devices = @(adb devices | Select-String '^(\S+)\s+device$' | ForEach-Object { $_.Matches[0].Groups[1].Value })
  if ($devices.Count -eq 0) { throw 'No authorized Android device. Plug in the tablet and accept the USB debugging prompt.' }
  if ($devices.Count -gt 1) { throw "Several devices attached ($($devices -join ', ')). Pass -Device or set ENCORE_TABLET." }
  $Device = $devices[0]
}
Write-Host "Device $Device | slot '$slotId' | package $package" -ForegroundColor Cyan

$shotDir = Join-Path $root 'build\tablet'
New-Item -ItemType Directory -Force $shotDir | Out-Null
$shotPath = Join-Path $shotDir "$slotId.png"

function Save-Screenshot {
  # exec-out keeps the PNG bytes binary-safe; cmd handles the raw redirect.
  cmd /c "adb -s $Device exec-out screencap -p > `"$shotPath`""
  if ((Get-Item $shotPath).Length -lt 1000) { throw 'Screenshot failed (is the tablet unlocked?).' }
  Write-Host "Screenshot: $shotPath" -ForegroundColor Green
}

if ($Screenshot) { Save-Screenshot; return }

if ($Run) {
  # Interactive: press r for hot reload, R for hot restart, q to quit.
  fvm flutter run -d $Device --debug
  return
}

$abi = (adb -s $Device shell getprop ro.product.cpu.abi).Trim()
$platform = switch -Wildcard ($abi) {
  'arm64*' { 'android-arm64' }
  'armeabi*' { 'android-arm' }
  'x86_64' { 'android-x64' }
  default { throw "Unsupported device ABI '$abi'." }
}

fvm flutter build apk --debug --target-platform $platform
if ($LASTEXITCODE -ne 0) { throw 'Build failed.' }
$apk = Join-Path $root 'build\app\outputs\flutter-apk\app-debug.apk'

adb -s $Device install -r -t $apk
if ($LASTEXITCODE -ne 0) { throw 'Install failed.' }
adb -s $Device shell am start -S -W -n "$package/com.encoresheets.encore_sheets.MainActivity" | Out-Null
if ($LASTEXITCODE -ne 0) { throw 'Launch failed.' }

Start-Sleep -Seconds $SettleSeconds
Save-Screenshot
