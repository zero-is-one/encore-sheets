# Watch mode for tool/tablet.ps1. Dot-sourced; not meant to be run directly.
#
# Runs `flutter run --machine` for this slot and drives it over the Flutter
# daemon JSON protocol:
#   - any save under lib/ or assets/ -> hot reload (~1-2s), falling back to a
#     hot restart if the reload is rejected
#   - a request written by `tablet.ps1` (trigger file) -> reload or restart
#   - pubspec.yaml or android/app/src changes -> rebuild and relaunch
# State is published to build/tablet/<slot>.status.json; output goes to
# build/tablet/<slot>.log.

function Get-WatchedFiles([string[]]$Paths) {
  # Never `Get-ChildItem <file> -Recurse`: Windows PowerShell 5.1 then treats the
  # name as a filter and searches the whole folder tree under it (build/ and
  # .dart_tool/ included), which took ~5s here and stalled the watch loop.
  foreach ($p in $Paths) {
    if (Test-Path -LiteralPath $p -PathType Leaf) {
      Get-Item -LiteralPath $p -ErrorAction SilentlyContinue
    } elseif (Test-Path -LiteralPath $p -PathType Container) {
      Get-ChildItem -LiteralPath $p -Recurse -File -ErrorAction SilentlyContinue
    }
  }
}

function Get-FileTimes([string[]]$Paths) {
  # Skips lib/l10n/app_localizations*.dart: Flutter regenerates those 26 files
  # from the .arb files during builds and hot reloads, so counting them as saves
  # made every launch and reload trigger a second, slow 26-library reload.
  # Edits to the .arb files still trigger a reload, which regenerates them.
  $map = @{}
  Get-WatchedFiles $Paths |
    Where-Object { -not ($_.Name -like 'app_localizations*.dart' -and $_.Directory.Name -eq 'l10n') } |
    ForEach-Object { $map[$_.FullName] = $_.LastWriteTimeUtc.Ticks }
  return $map
}

function Update-SourceTimes($Paths) {
  # Returns $true when anything under $Paths changed; records changed files as unapplied.
  $w = $script:tabletWatch
  $now = Get-FileTimes $Paths
  $changed = $now.Count -ne $w.srcTimes.Count
  foreach ($k in $now.Keys) {
    if ($w.srcTimes[$k] -ne $now[$k]) { $changed = $true; [void]$w.unapplied.Add($k) }
  }
  $w.srcTimes = $now
  return $changed
}

function Set-FilesTouched {
  # Flutter decides what to recompile from file timestamps and occasionally misses
  # an edit ("Reloaded 0 libraries"). Bumping the timestamps makes it notice.
  $w = $script:tabletWatch
  $stamp = [DateTime]::UtcNow
  foreach ($f in @($w.unapplied)) {
    if (Test-Path $f) {
      (Get-Item $f).LastWriteTimeUtc = $stamp
      $w.srcTimes[$f] = $stamp.Ticks
    }
  }
}

# Returns $null when a folder can't be read right now (e.g. Gradle is
# writing into android/app/build); callers skip that poll.
function Get-FilesStamp([string[]]$Paths) {
  try {
    $files = @(Get-WatchedFiles $Paths)
  } catch [System.UnauthorizedAccessException] {
    return $null
  }
  if ($files.Count -eq 0) { return '0' }
  $max = ($files | ForEach-Object { $_.LastWriteTimeUtc.Ticks } | Measure-Object -Maximum).Maximum
  return "$($files.Count)|$max"
}

function Write-WatchLog($Ctx, [string]$Text, [string]$Color = 'Gray', [switch]$Quiet) {
  $line = "$(Get-Date -Format 'HH:mm:ss') $Text"
  # Android system logcat is noisy: keep it in the log file, show only app (flutter) output.
  $logcat = $Text -match '^[VDIWEF]/' -and $Text -notmatch '^./flutter\s*\('
  if (-not $Quiet -and -not $logcat) { Write-Host $line -ForegroundColor $Color }
  Add-Content -Path $Ctx.Log -Value $line -Encoding UTF8
}

function Set-WatchStatus($Ctx, $State, [string]$Message, [string]$Request) {
  if (-not $script:tabletWatch) { $script:tabletWatch = @{ reloads = 0 } }
  $script:tabletWatch.state = $State
  if ($Request -and $Request -ne 'save' -and $State -in 'ready', 'error') {
    # Kept until the next answer, so a save-triggered reload that starts right
    # away can't hide this result from the tablet.ps1 waiting for it.
    $script:tabletWatch.answer = @{ request = $Request; state = $State; message = $Message }
  }
  [pscustomobject]@{
    slot    = $Ctx.SlotId
    package = $Ctx.Package
    pid     = $PID
    state   = $State          # starting | ready | reloading | error | stopped
    message = $Message
    request = $Request        # id of the trigger request this state answers
    answer  = $script:tabletWatch.answer  # last finished trigger request: request, state, message
    reloads = $script:tabletWatch.reloads
    root    = $Ctx.Root
    label   = $Ctx.Label
    color   = $Ctx.Color
    loaded  = $script:tabletWatch.loaded  # what the app last ran: branch, commit, dirty, loadedAt
    at      = (Get-Date).ToString('o')
  } | ConvertTo-Json | Set-Content $Ctx.Status -Encoding UTF8
}

function Send-BuildInfo($Ctx, [string]$Kind, [bool]$Fresh) {
  # Tells the app which code it now runs (ext.encore.buildInfo, see
  # lib/core/build_info/build_info.dart). Hot reloads keep the launch-time
  # dart-defines, so without this its badge would show a stale commit.
  $w = $script:tabletWatch
  if (-not $w.appId) { return }
  if ($Fresh) { $w.loaded = Get-BuildInfoValues $Ctx $Kind; $w.infoTries = 0 }
  $w.infoTries++
  $w.nextId++
  $w.infoCalls[$w.nextId] = $true
  $msg = @(@{
      id     = $w.nextId
      method = 'app.callServiceExtension'
      params = @{ appId = $w.appId; methodName = 'ext.encore.buildInfo'; params = $w.loaded }
    })
  $w.proc.StandardInput.WriteLine((ConvertTo-Json -InputObject $msg -Depth 6 -Compress))
  $w.proc.StandardInput.Flush()
}

function Send-Restart($Ctx, [bool]$Full, [string]$Request, [bool]$Retry = $false) {
  $w = $script:tabletWatch
  $w.nextId++
  $w.pending[$w.nextId] = @{ full = $Full; request = $Request; started = Get-Date; retry = $Retry }
  $msg = @(@{
      id     = $w.nextId
      method = 'app.restart'
      params = @{ appId = $w.appId; fullRestart = $Full; pause = $false; reason = 'tablet.ps1' }
    })
  $w.proc.StandardInput.WriteLine((ConvertTo-Json -InputObject $msg -Depth 5 -Compress))
  $w.proc.StandardInput.Flush()
  $kind = if ($Full) { 'Hot restart' } else { 'Hot reload' }
  Set-WatchStatus $Ctx 'reloading' "$kind requested" $Request
}

function Receive-DaemonLine($Ctx, [string]$Line) {
  $w = $script:tabletWatch
  if (-not $Line.StartsWith('[{')) { if ($Line.Trim()) { Write-WatchLog $Ctx $Line }; return }
  try { $msgs = $Line | ConvertFrom-Json } catch { Write-WatchLog $Ctx $Line; return }
  foreach ($m in $msgs) {
    if ($m.event) {
      switch ($m.event) {
        'app.started' {
          # Only accept reload requests once the app is fully up.
          $w.appId = $m.params.appId
          Write-WatchLog $Ctx 'App running. Watching lib/ and assets/ for changes.' 'Green'
          Send-BuildInfo $Ctx 'launch' $true
          Set-WatchStatus $Ctx 'ready' 'App started' $null
        }
        'app.log' { Write-WatchLog $Ctx "$($m.params.log)" }
        'daemon.logMessage' { Write-WatchLog $Ctx "[$($m.params.level)] $($m.params.message)" }
        'app.progress' { if ($m.params.message) { Write-WatchLog $Ctx $m.params.message } }
        'app.stop' { Write-WatchLog $Ctx 'App stopped.' 'Yellow'; $w.stopped = $true }
      }
      continue
    }
    if ($null -ne $m.id -and $w.infoCalls.ContainsKey([int]$m.id)) {
      # A restarted app may not have registered the extension yet: try again shortly.
      $w.infoCalls.Remove([int]$m.id)
      if (-not $m.error) { continue }
      if ($w.infoTries -lt 10) { $w.infoRetryAt = (Get-Date).AddMilliseconds(500) }
      else { Write-WatchLog $Ctx "Could not send build info to the app: $($m.error)" 'Yellow' }
      continue
    }
    if ($null -eq $m.id -or -not $w.pending.ContainsKey([int]$m.id)) { continue }
    $p = $w.pending[[int]$m.id]
    $w.pending.Remove([int]$m.id)
    $ms = [int]((Get-Date) - $p.started).TotalMilliseconds
    $failed = $m.error -or ($m.result -and $m.result.code -ne 0)
    $detail = if ($m.error) { "$($m.error)" } elseif ($m.result) { "$($m.result.message)" } else { '' }
    $missed = -not $failed -and -not $p.full -and $detail -match 'Reloaded 0 libraries' -and
      $w.unapplied.Count -gt 0
    if ($missed -and -not $p.retry) {
      Write-WatchLog $Ctx 'Flutter missed the changed files; re-stamping them and retrying.' 'Yellow'
      Set-FilesTouched
      Send-Restart $Ctx $false $p.request $true
    } elseif ($missed) {
      Write-WatchLog $Ctx 'Reload still saw no changes. Doing a hot restart.' 'Yellow'
      Send-Restart $Ctx $true $p.request
    } elseif (-not $failed) {
      $w.unapplied.Clear()
      $w.reloads++
      $kind = if ($p.full) { 'Hot restart' } else { 'Hot reload' }
      Write-WatchLog $Ctx "$kind OK in ${ms}ms $detail" 'Green'
      Send-BuildInfo $Ctx $(if ($p.full) { 'restart' } else { 'reload' }) $true
      Set-WatchStatus $Ctx 'ready' "$kind OK in ${ms}ms" $p.request
    } elseif (-not $p.full) {
      Write-WatchLog $Ctx "Hot reload rejected ($detail). Trying hot restart." 'Yellow'
      Send-Restart $Ctx $true $p.request
    } else {
      Write-WatchLog $Ctx "Hot restart failed: $detail" 'Red'
      Set-WatchStatus $Ctx 'error' "Hot restart failed: $detail" $p.request
    }
  }
}

function Invoke-WatchSession($Ctx) {
  # Returns 'relaunch' when native/dependency files change, otherwise 'exit'.
  $root = $Ctx.Root
  $srcPaths = @('lib', 'assets') | ForEach-Object { Join-Path $root $_ } | Where-Object { Test-Path $_ }
  $depPaths = @('pubspec.yaml', 'android\app\src', 'android\app\build.gradle.kts') |
    ForEach-Object { Join-Path $root $_ }

  $psi = New-Object System.Diagnostics.ProcessStartInfo
  $psi.FileName = (Get-Command fvm).Source
  $defines = (Get-DartDefineArgs $Ctx 'launch' | ForEach-Object { "`"$_`"" }) -join ' '
  $psi.Arguments = "flutter run --machine --debug -d $($Ctx.Device) $defines"
  $psi.WorkingDirectory = $root
  $psi.UseShellExecute = $false
  $psi.RedirectStandardInput = $true
  $psi.RedirectStandardOutput = $true
  $psi.RedirectStandardError = $true
  $psi.StandardOutputEncoding = [Text.Encoding]::UTF8
  $psi.StandardErrorEncoding = [Text.Encoding]::UTF8

  $script:tabletWatch = @{
    proc = $null; appId = $null; nextId = 0; pending = @{}; reloads = 0
    state = 'starting'; stopped = $false; lastRequest = $null; dirty = $false
    srcTimes = @{}; unapplied = New-Object 'System.Collections.Generic.HashSet[string]'
    loaded = $null; infoCalls = @{}; infoTries = 0; infoRetryAt = $null
  }
  $w = $script:tabletWatch
  $w.srcTimes = Get-FileTimes $srcPaths
  Set-WatchStatus $Ctx 'starting' 'Building and launching (first build can take minutes)' $null
  Write-WatchLog $Ctx "Starting flutter run for slot '$($Ctx.SlotId)' on $($Ctx.Device)..." 'Cyan'
  $w.proc = [System.Diagnostics.Process]::Start($psi)
  $out = $w.proc.StandardOutput.ReadLineAsync()
  $err = $w.proc.StandardError.ReadLineAsync()
  $depStamp = Get-FilesStamp $depPaths
  $nextPoll = Get-Date
  $result = 'exit'

  try {
    while (-not $w.proc.HasExited -and -not $w.stopped) {
      $busy = $false
      if ($out.IsCompleted) {
        if ($null -eq $out.Result) { break }
        Receive-DaemonLine $Ctx $out.Result
        $out = $w.proc.StandardOutput.ReadLineAsync(); $busy = $true
      }
      if ($err.IsCompleted -and $null -ne $err.Result) {
        Write-WatchLog $Ctx $err.Result 'DarkYellow'
        $err = $w.proc.StandardError.ReadLineAsync(); $busy = $true
      }
      if ($busy) { continue }
      Start-Sleep -Milliseconds 100
      if ((Get-Date) -lt $nextPoll) { continue }
      $nextPoll = (Get-Date).AddMilliseconds(400)

      $newDep = Get-FilesStamp $depPaths
      if ($null -eq $newDep) { continue }
      if ($null -eq $depStamp) { $depStamp = $newDep; continue }
      if ($newDep -ne $depStamp) {
        Write-WatchLog $Ctx 'pubspec/native files changed. Rebuilding...' 'Yellow'
        $result = 'relaunch'; break
      }
      if (Update-SourceTimes $srcPaths) { $w.dirty = $true }
      if ($w.infoRetryAt -and (Get-Date) -ge $w.infoRetryAt) {
        $w.infoRetryAt = $null
        Send-BuildInfo $Ctx $w.loaded.kind $false
      }

      $ready = $w.appId -and $w.pending.Count -eq 0
      if (-not $ready) { continue }
      if (Test-Path $Ctx.Trigger) {
        $t = Get-Content $Ctx.Trigger -Raw | ConvertFrom-Json
        Remove-Item $Ctx.Trigger -ErrorAction SilentlyContinue
        $w.lastRequest = $t.req; $w.dirty = $false
        Send-Restart $Ctx ([bool]$t.full) $t.req
      } elseif ($w.dirty) {
        $w.dirty = $false
        Send-Restart $Ctx $false 'save'
      }
    }
  } finally {
    # Through cmd: with $ErrorActionPreference = 'Stop', PowerShell 5.1 turns
    # taskkill's stderr (e.g. a child that is already exiting) into a
    # terminating error that would stop the watcher mid-rebuild.
    if (-not $w.proc.HasExited) { cmd /c "taskkill /PID $($w.proc.Id) /T /F >nul 2>&1" }
  }
  if ($result -eq 'exit') { Write-WatchLog $Ctx "flutter run exited (code $($w.proc.ExitCode))." 'Yellow' }
  return $result
}

function Start-Watch($Ctx) {
  if (Test-WatcherAlive $Ctx) { throw "A watcher for slot '$($Ctx.SlotId)' is already running." }
  Remove-Item $Ctx.Trigger, $Ctx.Log -ErrorAction SilentlyContinue
  try {
    while ((Invoke-WatchSession $Ctx) -eq 'relaunch') { }
  } finally {
    Set-WatchStatus $Ctx 'stopped' 'Watcher stopped' $null
  }
}
