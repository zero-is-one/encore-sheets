# Shared helpers for tool/tablet.ps1. Dot-sourced; not meant to be run directly.

function Initialize-Tooling {
  # Make machine-level installs visible even in shells started before they existed.
  $sdk = $env:ANDROID_HOME
  if (-not $sdk) { $sdk = [Environment]::GetEnvironmentVariable('ANDROID_HOME', 'User') }
  if (-not $sdk) { throw 'ANDROID_HOME is not set. See CLAUDE.md > Machine setup.' }
  $env:ANDROID_HOME = $sdk
  $jdk = $env:JAVA_HOME
  if (-not $jdk) { $jdk = [Environment]::GetEnvironmentVariable('JAVA_HOME', 'User') }
  if ($jdk) { $env:JAVA_HOME = $jdk; $env:Path = "$jdk\bin;$env:Path" }
  $env:Path = "$sdk\platform-tools;$env:LOCALAPPDATA\Programs\fvm;$env:Path"
  foreach ($cmd in 'adb', 'fvm') {
    if (-not (Get-Command $cmd -ErrorAction SilentlyContinue)) {
      throw "$cmd not found. See CLAUDE.md > Machine setup."
    }
  }
}

function Resolve-SlotId([string]$Slot, [string]$Root) {
  # One installed app per checkout, keyed by the git branch by default.
  if (-not $Slot) {
    try { $Slot = (git -C $Root branch --show-current 2>$null) } catch { $Slot = $null }
    if (-not $Slot) { $Slot = Split-Path -Leaf $Root }  # detached HEAD or no git
  }
  $id = ($Slot.ToLower() -replace '[^a-z0-9]', '_').Trim('_')
  if (-not $id) { $id = 'dev' }
  return $id
}

function Resolve-Device([string]$Device) {
  # ENCORE_TABLET serial or -Device, else the only attached device.
  if ($Device) { return $Device }
  $devices = @(adb devices | Select-String '^(\S+)\s+device$' |
      ForEach-Object { $_.Matches[0].Groups[1].Value })
  if ($devices.Count -eq 0) {
    throw 'No authorized Android device. Plug in the tablet and accept the USB debugging prompt.'
  }
  if ($devices.Count -gt 1) {
    throw "Several devices attached ($($devices -join ', ')). Pass -Device or set ENCORE_TABLET."
  }
  return $devices[0]
}

function New-TabletContext([string]$Root, [string]$Slot, [string]$Device) {
  Initialize-Tooling
  $slotId = Resolve-SlotId $Slot $Root
  $label = Get-SlotLabel $Slot $Root
  $color = Get-SlotColor $slotId
  # Read by android/app/build.gradle.kts: package suffix, launcher name, icon band.
  $env:ENCORE_DEV_SLOT = $slotId
  $env:ENCORE_DEV_LABEL = $label
  $env:ENCORE_DEV_COLOR = $color
  $stateDir = Join-Path $Root 'build\tablet'
  New-Item -ItemType Directory -Force $stateDir | Out-Null
  return [pscustomobject]@{
    Root     = $Root
    SlotId   = $slotId
    Label    = $label
    Color    = $color
    Device   = Resolve-Device $Device
    Package  = "com.encoresheets.encore_sheets.dev.$slotId"
    Activity = 'com.encoresheets.encore_sheets.MainActivity'
    Shot     = Join-Path $stateDir "$slotId.png"
    Status   = Join-Path $stateDir "$slotId.status.json"
    Trigger  = Join-Path $stateDir "$slotId.trigger.json"
    Log      = Join-Path $stateDir "$slotId.log"
  }
}

function Show-App($Ctx) {
  # Bring this slot's app to the front without restarting it.
  # (am warns "intent delivered to running instance" when it's already in front; that's fine.)
  cmd /c "adb -s $($Ctx.Device) shell am start -n $($Ctx.Package)/$($Ctx.Activity) >nul 2>&1"
}

function Save-Screenshot($Ctx) {
  # exec-out keeps the PNG bytes binary-safe; cmd handles the raw redirect.
  cmd /c "adb -s $($Ctx.Device) exec-out screencap -p > `"$($Ctx.Shot)`""
  if ((Get-Item $Ctx.Shot).Length -lt 1000) { throw 'Screenshot failed (is the tablet unlocked?).' }
  Write-Host "Screenshot: $($Ctx.Shot)" -ForegroundColor Green
}

function Read-WatchStatus($Ctx) {
  if (-not (Test-Path $Ctx.Status)) { return $null }
  try { return Get-Content $Ctx.Status -Raw | ConvertFrom-Json } catch { return $null }
}

function Test-WatcherAlive($Ctx) {
  $s = Read-WatchStatus $Ctx
  if (-not $s -or $s.state -eq 'stopped') { return $false }
  return [bool](Get-Process -Id $s.pid -ErrorAction SilentlyContinue)
}

function Invoke-FullInstall($Ctx, [int]$SettleSeconds) {
  # Slow path (~30s): build an APK, install it, cold-start it.
  $abi = (adb -s $Ctx.Device shell getprop ro.product.cpu.abi).Trim()
  $platform = switch -Wildcard ($abi) {
    'arm64*' { 'android-arm64' }
    'armeabi*' { 'android-arm' }
    'x86_64' { 'android-x64' }
    default { throw "Unsupported device ABI '$abi'." }
  }
  $defines = Get-DartDefineArgs $Ctx 'install'
  fvm flutter build apk --debug --target-platform $platform @defines
  if ($LASTEXITCODE -ne 0) { throw 'Build failed.' }
  $apk = Join-Path $Ctx.Root 'build\app\outputs\flutter-apk\app-debug.apk'
  adb -s $Ctx.Device install -r -t $apk
  if ($LASTEXITCODE -ne 0) { throw 'Install failed.' }
  adb -s $Ctx.Device shell am start -S -W -n "$($Ctx.Package)/$($Ctx.Activity)" | Out-Null
  if ($LASTEXITCODE -ne 0) { throw 'Launch failed.' }
  Start-Sleep -Seconds $SettleSeconds
}

function Request-Reload($Ctx, [bool]$Full, [int]$TimeoutSeconds = 300) {
  # Ask the running watcher (tablet.ps1 -Watch) to hot reload/restart; wait for the result.
  $req = [guid]::NewGuid().ToString('N')
  @{ req = $req; full = $Full } | ConvertTo-Json -Compress | Set-Content $Ctx.Trigger
  $deadline = (Get-Date).AddSeconds($TimeoutSeconds)
  while ((Get-Date) -lt $deadline) {
    Start-Sleep -Milliseconds 250
    $s = Read-WatchStatus $Ctx
    if ($s -and $s.answer -and $s.answer.request -eq $req) { return $s.answer }
    if ($s -and $s.request -eq $req -and $s.state -in 'ready', 'error') { return $s }
    if (-not (Test-WatcherAlive $Ctx)) { throw 'Watcher stopped while reloading. See the log.' }
  }
  throw "Timed out waiting for reload. See $($Ctx.Log)."
}
