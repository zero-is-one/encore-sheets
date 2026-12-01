# Watch mode for tool/tablet.ps1. Dot-sourced; not meant to be run directly.
#
# Runs `flutter run --machine` for this slot (or `flutter attach` to the
# installed copy when nothing native changed, see launch.ps1) and drives it
# over the Flutter daemon JSON protocol:
#   - any save under lib/ or assets/ -> hot reload (~1-2s), falling back to a
#     hot restart if the reload is rejected
#   - a request written by `tablet.ps1` (trigger file) -> reload or restart
#   - pubspec.yaml or android/app/src changes -> rebuild and relaunch
# State is published to build/tablet/<slot>.status.json; output goes to
# build/tablet/<slot>.log.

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
          if ($w.mode -eq 'attach') {
            # The installed copy runs the code it was built with: load the current code.
            Write-WatchLog $Ctx 'Attached. Hot restarting to load the current code...' 'Cyan'
            Send-Restart $Ctx $true 'attach'
          } else {
            Save-InstallRecord $Ctx
            Write-WatchLog $Ctx 'App running. Watching lib/ and assets/ for changes.' 'Green'
            Send-BuildInfo $Ctx 'launch' $true
            Set-WatchStatus $Ctx 'ready' 'App started' $null
          }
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
      if ($p.request -eq 'attach') { Write-WatchLog $Ctx 'App running. Watching lib/ and assets/ for changes.' 'Green' }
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

function Invoke-WatchSession($Ctx, [bool]$ForceBuild) {
  # Returns 'relaunch' when native/dependency files change, 'build' when
  # attaching failed, otherwise 'exit'.
  $root = $Ctx.Root
  $srcPaths = @('lib', 'assets') | ForEach-Object { Join-Path $root $_ } | Where-Object { Test-Path $_ }
  $depPaths = @('pubspec.yaml', 'android\app\src', 'android\app\build.gradle.kts') |
    ForEach-Object { Join-Path $root $_ }

  $script:tabletWatch = @{
    proc = $null; appId = $null; nextId = 0; pending = @{}; reloads = 0
    state = 'starting'; stopped = $false; lastRequest = $null; dirty = $false
    srcTimes = @{}; unapplied = New-Object 'System.Collections.Generic.HashSet[string]'
    loaded = $null; infoCalls = @{}; infoTries = 0; infoRetryAt = $null
    mode = 'run'; stamp = Get-NativeStamp $Ctx
  }
  $w = $script:tabletWatch
  $w.srcTimes = Get-FileTimes $srcPaths
  $url = $null
  if (-not $ForceBuild -and (Test-CanAttach $Ctx $w.stamp)) {
    Set-WatchStatus $Ctx 'starting' 'Attaching to the installed app' $null
    Write-WatchLog $Ctx "Native files unchanged since slot '$($Ctx.SlotId)' was installed: attaching instead of building..." 'Cyan'
    $url = Start-InstalledApp $Ctx
    if ($url) { $w.mode = 'attach' }
    else { Write-WatchLog $Ctx 'The installed app did not start. Building instead.' 'Yellow' }
  }
  if ($w.mode -eq 'run') {
    Set-WatchStatus $Ctx 'starting' 'Building and launching (first build can take minutes)' $null
    Write-WatchLog $Ctx "Starting flutter run for slot '$($Ctx.SlotId)' on $($Ctx.Device)..." 'Cyan'
  }
  $attachDeadline = (Get-Date).AddSeconds(180)
  $w.proc = [System.Diagnostics.Process]::Start((New-FlutterStartInfo $Ctx $url))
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
      if ($w.mode -eq 'attach' -and -not $w.appId -and (Get-Date) -gt $attachDeadline) {
        Write-WatchLog $Ctx 'Attaching is taking too long. Building instead.' 'Yellow'
        $result = 'build'; break
      }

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
  if ($result -eq 'exit' -and $w.mode -eq 'attach' -and -not $w.appId) {
    Write-WatchLog $Ctx 'flutter attach exited before connecting. Building instead.' 'Yellow'
    $result = 'build'
  }
  if ($result -eq 'exit') { Write-WatchLog $Ctx "flutter $($w.mode) exited (code $($w.proc.ExitCode))." 'Yellow' }
  return $result
}

function Start-Watch($Ctx) {
  if (Test-WatcherAlive $Ctx) { throw "A watcher for slot '$($Ctx.SlotId)' is already running." }
  Remove-Item $Ctx.Trigger, $Ctx.Log -ErrorAction SilentlyContinue
  try {
    $result = 'relaunch'
    while ($result -ne 'exit') { $result = Invoke-WatchSession $Ctx ($result -eq 'build') }
  } finally {
    Set-WatchStatus $Ctx 'stopped' 'Watcher stopped' $null
  }
}
