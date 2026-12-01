# The machine-wide lock for heavy jobs (full test suites, full analyze, builds).
# Dot-sourced by tool/heavy.ps1, tool/close-branch.ps1 and the tablet watcher.

$script:HeavyMutexName = 'Local\EncoreSheetsHeavyJob'

function Enter-HeavyLock([string]$What) {
  # Returns the held mutex; pass it to Exit-HeavyLock. Waits as long as needed,
  # saying so every minute.
  $m = New-Object System.Threading.Mutex($false, $script:HeavyMutexName)
  $got = $false
  try { $got = $m.WaitOne(0) } catch [System.Threading.AbandonedMutexException] { $got = $true }
  if (-not $got) {
    Write-Host "Waiting for another heavy job (test suite or build) to finish before: $What" -ForegroundColor Yellow
    while (-not $got) {
      try { $got = $m.WaitOne(60000) } catch [System.Threading.AbandonedMutexException] { $got = $true }
      if (-not $got) { Write-Host '  ...still waiting' -ForegroundColor DarkYellow }
    }
  }
  return $m
}

function Exit-HeavyLock($Mutex) {
  if (-not $Mutex) { return }
  try { $Mutex.ReleaseMutex() } catch { }
  $Mutex.Dispose()
}

function Invoke-WithHeavyLock([string]$What, [scriptblock]$Body) {
  $m = Enter-HeavyLock $What
  try { & $Body } finally { Exit-HeavyLock $m }
}
