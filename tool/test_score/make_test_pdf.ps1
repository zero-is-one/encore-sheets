# Prints tool/test_score/minuet_in_g.html to assets/test_scores/minuet_in_g.pdf
# with headless Microsoft Edge (needs network access for the abcjs script).
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
$edge = "${env:ProgramFiles(x86)}\Microsoft\Edge\Application\msedge.exe"
if (-not (Test-Path $edge)) { throw "Microsoft Edge not found at $edge" }
$src = Join-Path $PSScriptRoot 'minuet_in_g.html'
$out = Join-Path $root 'assets\test_scores\minuet_in_g.pdf'
New-Item -ItemType Directory -Force (Split-Path $out) | Out-Null
$profile = Join-Path $env:TEMP 'encore-edge-print-profile'
$url = 'file:///' + ($src -replace '\\', '/')
Start-Process -FilePath $edge -Wait -NoNewWindow -ArgumentList @(
  '--headless=new', '--disable-gpu', "--user-data-dir=$profile",
  '--no-pdf-header-footer', '--virtual-time-budget=8000',
  "--print-to-pdf=$out", $url
)
if (-not (Test-Path $out)) { throw 'PDF was not written.' }
Write-Host "Wrote $out ($((Get-Item $out).Length) bytes)"
