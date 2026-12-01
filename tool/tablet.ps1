<#
.SYNOPSIS
  Show this checkout's app on the USB test tablet, as fast as possible.

.DESCRIPTION
  Each checkout/worktree installs its own copy of the debug app, keyed by a
  "slot" (default: the current git branch), so several sessions can share one
  tablet without overwriting each other. The launcher names it after the branch
  ("<branch> . Encore", without a "claude/" prefix) and puts a band in the
  slot's colour on its icon. In the app, a small badge shows the slot, commit
  and load time; tap it to shrink it to a dot.

  Fast path: start `-Watch` once (it keeps `flutter run` alive). From then on
  every save under lib/ hot-reloads in ~1-2s, and a plain `tablet.ps1` asks the
  watcher to reload, brings the app to the front, and takes a screenshot.
  Without a watcher, `tablet.ps1` does a full build + install (~30s).

.EXAMPLE
  .\tool\tablet.ps1 -Watch           # long-running: hot reload on every save
  .\tool\tablet.ps1                  # reload (or full install) + screenshot
  .\tool\tablet.ps1 -Full            # hot restart instead of hot reload (resets app state)
  .\tool\tablet.ps1 -Screenshot      # screenshot only
  .\tool\tablet.ps1 -Stop            # stop this slot's watcher
  .\tool\tablet.ps1 -Slot reader-ui  # override the slot name
  .\tool\tablet.ps1 -List            # every dev copy on the tablet, and what it runs
  .\tool\tablet.ps1 -Prune           # list dev copies whose branch or worktree is gone
  .\tool\tablet.ps1 -Prune -Force    # ...and uninstall them (deletes their data)
#>
[CmdletBinding()]
param(
  [string]$Slot,
  [string]$Device = $env:ENCORE_TABLET,
  [switch]$Watch,
  [switch]$Full,
  [switch]$Screenshot,
  [switch]$Stop,
  [switch]$List,
  [switch]$Prune,
  [switch]$Force,
  [int]$SettleSeconds = 4
)

$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
Set-Location $root
. (Join-Path $PSScriptRoot 'tablet\common.ps1')
. (Join-Path $PSScriptRoot 'tablet\checkout.ps1')
. (Join-Path $PSScriptRoot 'tablet\slots.ps1')
. (Join-Path $PSScriptRoot 'tablet\files.ps1')
. (Join-Path $PSScriptRoot 'tablet\launch.ps1')
. (Join-Path $PSScriptRoot 'tablet\watch.ps1')

$ctx = New-TabletContext $root $Slot $Device
Write-Host "Device $($ctx.Device) | slot '$($ctx.SlotId)' | package $($ctx.Package)" -ForegroundColor Cyan

if ($Stop) {
  $s = Read-WatchStatus $ctx
  if (Test-WatcherAlive $ctx) {
    cmd /c "taskkill /PID $($s.pid) /T /F >nul 2>&1"
    Write-Host "Stopped watcher for slot '$($ctx.SlotId)'." -ForegroundColor Green
  } else { Write-Host "No watcher running for slot '$($ctx.SlotId)'." }
  if ($s) { $s.state = 'stopped'; $s | ConvertTo-Json | Set-Content $ctx.Status -Encoding UTF8 }
  return
}
if ($List) { Show-SlotList $ctx; return }
if ($Prune) { Invoke-SlotPrune $ctx ([bool]$Force); return }
if ($Watch) { Start-Watch $ctx; return }
if ($Screenshot) { Save-Screenshot $ctx; return }

if (Test-WatcherAlive $ctx) {
  $s = Request-Reload $ctx ([bool]$Full)
  Show-App $ctx
  Start-Sleep -Milliseconds 800  # let the reloaded frame render
  Save-Screenshot $ctx
  if ($s.state -eq 'error') { throw "$($s.message) See $($ctx.Log)." }
  Write-Host $s.message -ForegroundColor Green
  return
}

Write-Host 'No watcher running for this slot; doing a full build + install.' -ForegroundColor Yellow
Write-Host "Tip: start '.\tool\tablet.ps1 -Watch' once for ~1-2s updates." -ForegroundColor Yellow
Invoke-FullInstall $ctx $SettleSeconds
Save-Screenshot $ctx
