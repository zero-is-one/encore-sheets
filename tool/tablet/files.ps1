# File watching for tool/tablet.ps1 -Watch: which files changed since the last
# reload, and whether native/dependency files changed. Dot-sourced; not meant
# to be run directly.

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
