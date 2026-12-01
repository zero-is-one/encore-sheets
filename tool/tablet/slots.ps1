# -List and -Prune for tool/tablet.ps1: every dev copy of the app on the
# tablet, and which checkout each one came from. Dot-sourced; not meant to
# be run directly.

$script:DevPackage = 'com.encoresheets.encore_sheets.dev'

function Get-InstalledSlots([string]$Device) {
  # Slot ids of the installed dev copies ('' for a plain `flutter run`, no slot).
  $prefix = $script:DevPackage
  return @(adb -s $Device shell pm list packages $prefix | ForEach-Object {
      $pkg = "$_".Trim() -replace '^package:', ''
      if ($pkg -eq $prefix) { '' }
      elseif ($pkg.StartsWith("$prefix.")) { $pkg.Substring($prefix.Length + 1) }
    })
}

function Get-FrontPackage([string]$Device) {
  $line = adb -s $Device shell dumpsys activity activities |
    Select-String 'topResumedActivity|mResumedActivity' | Select-Object -First 1
  if ($line -and "$line" -match '\s([\w.]+)/') { return $Matches[1] }
  return $null
}

function Get-Checkouts([string]$Root) {
  # This repo's main checkout and its worktrees, with the slot each one uses.
  $paths = @(git -C $Root worktree list --porcelain | Where-Object { $_ -like 'worktree *' } |
      ForEach-Object { ($_.Substring(9)) -replace '/', '\' })
  return @($paths | Where-Object { Test-Path $_ } | ForEach-Object {
      $info = Get-CheckoutInfo $_
      $info | Add-Member -NotePropertyName slot -NotePropertyValue (Resolve-SlotId $null $_) -PassThru
    })
}

function Get-SlotStatuses($Checkouts) {
  # Every watcher status file in every checkout, keyed by slot id.
  $map = @{}
  foreach ($c in $Checkouts) {
    $dir = Join-Path $c.root 'build\tablet'
    Get-ChildItem $dir -Filter '*.status.json' -ErrorAction SilentlyContinue | ForEach-Object {
      try { $s = Get-Content $_.FullName -Raw | ConvertFrom-Json } catch { return }
      $alive = $s.state -ne 'stopped' -and [bool](Get-Process -Id $s.pid -ErrorAction SilentlyContinue)
      $s | Add-Member -NotePropertyName alive -NotePropertyValue $alive -Force
      $s | Add-Member -NotePropertyName checkout -NotePropertyValue $c.root -Force
      $map[$s.slot] = $s
    }
  }
  return $map
}

function Format-Loaded($Loaded) {
  if (-not $Loaded) { return '' }
  $mark = if ($Loaded.dirty -eq 'true') { '+changes' } else { '' }
  return "$($Loaded.commit)$mark"
}

function Show-SlotList($Ctx) {
  $checkouts = Get-Checkouts $Ctx.Root
  $statuses = Get-SlotStatuses $checkouts
  $front = Get-FrontPackage $Ctx.Device
  $rows = foreach ($slot in (Get-InstalledSlots $Ctx.Device)) {
    $pkg = if ($slot) { "$($script:DevPackage).$slot" } else { $script:DevPackage }
    $s = $statuses[$slot]
    $c = $checkouts | Where-Object { $_.slot -eq $slot } | Select-Object -First 1
    $where = if ($c) { $c.worktree } elseif ($s) { Split-Path -Leaf $s.checkout } else { '(none)' }
    $watcher = if (-not $s) { '' } elseif ($s.alive) { $s.state } else { 'stopped' }
    $loadedAt = if ($s -and $s.loaded) { ([datetime]$s.loaded.loadedAt).ToString('MM-dd HH:mm') } else { '' }
    [pscustomobject]@{
      Front    = if ($pkg -eq $front) { '>' } else { '' }
      Slot     = if ($slot) { $slot } else { '(dev)' }
      Checkout = $where
      Branch   = if ($c) { $c.branch } elseif ($s -and $s.loaded) { $s.loaded.branch } else { '' }
      Running  = if ($s) { Format-Loaded $s.loaded } else { '' }
      Loaded   = $loadedAt
      Watcher  = $watcher
    }
  }
  if (-not $rows) { Write-Host 'No dev copies of the app on the tablet.'; return }
  $rows | Format-Table -AutoSize | Out-String -Width 200 | Write-Host
  Write-Host 'Running: the commit the app last loaded (+changes: with uncommitted edits).' -ForegroundColor DarkGray
}

function Get-StaleSlots($Ctx) {
  # Installed slots with no checkout using them and no live watcher.
  $checkouts = Get-Checkouts $Ctx.Root
  $statuses = Get-SlotStatuses $checkouts
  $used = @($checkouts | ForEach-Object { $_.slot })
  return @(Get-InstalledSlots $Ctx.Device | Where-Object {
      $_ -and $_ -notin $used -and -not ($statuses[$_] -and $statuses[$_].alive)
    })
}

function Invoke-SlotPrune($Ctx, [bool]$Force) {
  $stale = Get-StaleSlots $Ctx
  if ($stale.Count -eq 0) { Write-Host 'No stale dev copies.' -ForegroundColor Green; return }
  Write-Host "Dev copies whose branch or worktree is gone:"
  $stale | ForEach-Object { Write-Host "  $($script:DevPackage).$_" }
  if (-not $Force) {
    Write-Host "Run with -Force to uninstall these $($stale.Count). Their data (imported scores, settings) is deleted." -ForegroundColor Yellow
    return
  }
  foreach ($slot in $stale) {
    $pkg = "$($script:DevPackage).$slot"
    adb -s $Ctx.Device uninstall $pkg | Out-Null
    if ($LASTEXITCODE -eq 0) { Write-Host "Uninstalled $pkg" -ForegroundColor Green }
    else { Write-Host "Could not uninstall $pkg" -ForegroundColor Red }
  }
}
