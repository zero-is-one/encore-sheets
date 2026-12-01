# How tool/tablet.ps1 -Watch starts the app: build and install it with
# `flutter run`, or attach to the copy already installed when nothing native
# changed since it was built (no Gradle, no install). Dot-sourced; not meant
# to be run directly.

# What an installed copy depends on beyond Dart code and assets. A change to
# any of these needs a real build.
$script:NativePaths = @(
  'pubspec.yaml', 'pubspec.lock', '.fvmrc', 'android\app\src', 'android\app\build.gradle.kts',
  'android\build.gradle.kts', 'android\settings.gradle.kts', 'android\gradle.properties'
)

function Get-LaunchDefineArgs($Ctx) {
  # Only values that stay the same for a slot. Flutter keys its build and
  # compiler caches on the dart-defines, so a changing value (commit, time)
  # made every launch a full rebuild. The watcher sends the rest to the app
  # as soon as it runs (Send-BuildInfo).
  $v = Get-BuildInfoValues $Ctx 'launch'
  foreach ($k in 'slot', 'branch', 'worktree', 'color') {
    "--dart-define=ENCORE_BUILD_$($k.ToUpper())=$($v[$k])"
  }
}

function Get-NativeStamp($Ctx) {
  # A hash of everything a build bakes into the APK besides Dart code. By
  # content: builds rewrite some of these files (`pub get` rewrites
  # pubspec.lock) without changing them.
  $paths = $script:NativePaths | ForEach-Object { Join-Path $Ctx.Root $_ }
  $parts = @(Get-WatchedFiles $paths | Sort-Object FullName |
      ForEach-Object { "$($_.FullName)|$((Get-FileHash -LiteralPath $_.FullName -Algorithm SHA256).Hash)" })
  $parts += "label=$($Ctx.Label)", "color=$($Ctx.Color)"
  $parts += @(Get-LaunchDefineArgs $Ctx)
  $sha = [Security.Cryptography.SHA256]::Create()
  $bytes = $sha.ComputeHash([Text.Encoding]::UTF8.GetBytes($parts -join "`n"))
  return ([BitConverter]::ToString($bytes) -replace '-', '').ToLower()
}

function Get-InstalledUpdateTime($Ctx) {
  # When this slot's package was last installed on the device; $null if it isn't.
  $hit = adb -s $Ctx.Device shell dumpsys package $Ctx.Package |
    Select-String 'lastUpdateTime=(.+)' | Select-Object -First 1
  if ($hit) { return $hit.Matches[0].Groups[1].Value.Trim() }
  return $null
}

function Get-InstallRecordPath($Ctx) { Join-Path (Split-Path $Ctx.Status) "$($Ctx.SlotId).install.json" }

function Save-InstallRecord($Ctx) {
  # After `flutter run` installed and started the app: what it was built from.
  # Stamped now rather than before the build, which may have updated
  # pubspec.lock. (A real native edit during the build makes the watcher
  # rebuild anyway.)
  [pscustomobject]@{
    stamp   = Get-NativeStamp $Ctx
    device  = $Ctx.Device
    updated = Get-InstalledUpdateTime $Ctx
    at      = (Get-Date).ToString('o')
  } | ConvertTo-Json | Set-Content (Get-InstallRecordPath $Ctx) -Encoding UTF8
}

function Test-CanAttach($Ctx, [string]$Stamp) {
  # The installed copy is the one this checkout built, from the same native files.
  # A reinstall by anything else (tablet.ps1 without a watcher, another
  # checkout on the same slot) changes lastUpdateTime and forces a build.
  $path = Get-InstallRecordPath $Ctx
  if (-not (Test-Path $path)) { return $false }
  try { $r = Get-Content $path -Raw | ConvertFrom-Json } catch { return $false }
  if ($r.stamp -ne $Stamp -or $r.device -ne $Ctx.Device -or -not $r.updated) { return $false }
  return $r.updated -eq (Get-InstalledUpdateTime $Ctx)
}

function Start-InstalledApp($Ctx, [int]$TimeoutSeconds = 30) {
  # Cold-starts the installed copy and returns its VM service URL, read from
  # that process's own log lines. (`flutter attach` without a URL can pick up
  # a URL from an earlier run that is still in logcat, and then hangs.)
  adb -s $Ctx.Device shell am start -S -W -n "$($Ctx.Package)/$($Ctx.Activity)" | Out-Null
  $procId = "$(adb -s $Ctx.Device shell pidof $Ctx.Package)".Trim()
  if (-not $procId) { return $null }
  $deadline = (Get-Date).AddSeconds($TimeoutSeconds)
  while ((Get-Date) -lt $deadline) {
    $hit = adb -s $Ctx.Device logcat -d --pid=$procId -s flutter |
      Select-String 'Dart VM service is listening on (http\S+)' | Select-Object -Last 1
    if ($hit) { return $hit.Matches[0].Groups[1].Value }
    Start-Sleep -Milliseconds 250
  }
  return $null
}

function New-FlutterStartInfo($Ctx, [string]$VmServiceUrl) {
  # `flutter attach` to $VmServiceUrl when given, else `flutter run` (build + install).
  $psi = New-Object System.Diagnostics.ProcessStartInfo
  $psi.FileName = (Get-Command fvm).Source
  $defines = (Get-LaunchDefineArgs $Ctx | ForEach-Object { "`"$_`"" }) -join ' '
  $psi.Arguments = if ($VmServiceUrl) {
    "flutter attach --machine -d $($Ctx.Device) --debug-url $VmServiceUrl $defines"
  } else {
    "flutter run --machine --debug -d $($Ctx.Device) $defines"
  }
  $psi.WorkingDirectory = $Ctx.Root
  $psi.UseShellExecute = $false
  $psi.RedirectStandardInput = $true
  $psi.RedirectStandardOutput = $true
  $psi.RedirectStandardError = $true
  $psi.StandardOutputEncoding = [Text.Encoding]::UTF8
  $psi.StandardErrorEncoding = [Text.Encoding]::UTF8
  return $psi
}
