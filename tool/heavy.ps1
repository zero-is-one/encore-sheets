<#
.SYNOPSIS
  Run a heavy job (full test suite, full analyze, a build) one at a time across
  every checkout and session on this machine.

.DESCRIPTION
  The dev machine has 8 GB of RAM. Two full test suites or Gradle builds at
  once have run it out of memory, so every heavy job waits for a machine-wide
  lock first. Scoped checks (one folder's analyze, a few test files) don't
  need it. tool/close-branch.ps1 and the tablet watcher's Gradle builds take
  the same lock. Everything after the script name is the command, passed on
  as is (no parameters of its own, so flags like -Command reach the command).

.EXAMPLE
  .\tool\heavy.ps1 fvm flutter test --no-pub --reporter compact
  .\tool\heavy.ps1 fvm flutter build apk --debug
#>
$ErrorActionPreference = 'Continue'
. (Join-Path $PSScriptRoot 'heavy-lock.ps1')

if (-not $args.Count) { Write-Host 'Usage: .\tool\heavy.ps1 <command> [arguments]' -ForegroundColor Yellow; exit 2 }
$exe = $args[0]
$rest = @($args | Select-Object -Skip 1)
$script:code = 0
Invoke-WithHeavyLock "$($args -join ' ')" {
  & $exe @rest
  $script:code = $LASTEXITCODE
}
exit $script:code
