# Runs `fvm flutter analyze <args>` one at a time across every checkout and
# worktree on this machine, so parallel agents queue instead of each starting
# its own analysis server. Runs at below-normal priority. Examples:
#   tool/analyze.ps1                        # whole project
#   tool/analyze.ps1 lib/features/reader    # just what you touched
$mutex = New-Object System.Threading.Mutex($false, 'Global\encore-sheets-analyze')
$owned = $false
try {
  try {
    if (-not $mutex.WaitOne(0)) {
      Write-Host 'Another analyze run is in progress; waiting for it to finish...'
      $null = $mutex.WaitOne()
    }
  } catch [System.Threading.AbandonedMutexException] {
    # The previous holder died without releasing; the mutex is ours now.
  }
  $owned = $true
  # Child processes (fvm, flutter, dart) inherit BelowNormal from this one.
  (Get-Process -Id $PID).PriorityClass = 'BelowNormal'
  fvm flutter analyze @args
  exit $LASTEXITCODE
} finally {
  if ($owned) { $mutex.ReleaseMutex() }
  $mutex.Dispose()
}
