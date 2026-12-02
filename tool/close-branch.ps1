<#
.SYNOPSIS
  Close a branch's worktree: park it, merge it into main, or discard it.

.DESCRIPTION
  -Preview    what closing would involve: leftovers (uncommitted or new
              files), commits not in main, whether it's merged. Changes nothing.
  -Mode Park  commit leftovers as a WIP commit on the branch, then remove the
              worktree. The branch stays, so the work can be picked up again.
  -Mode Merge stop if there are leftovers, unless -CommitLeftovers. Run analyze
              and the tests (skip with -SkipChecks), merge into main in the main
              checkout, then remove the worktree and delete the merged branch.
              On a failed check or a conflict nothing is changed.
  -Mode Discard  delete the worktree and the branch, leftovers included.
              Needs -ConfirmBranch <branch name>. Can't be undone.
  Every mode first stops the worktree's tablet watcher and, after closing,
  uninstalls the branch's own tablet copy if it has one (not the shared app).
  -Json prints one JSON object at the end, for the session board.

.EXAMPLE
  .\tool\close-branch.ps1 claude/piano-tool-722271 -Preview
  .\tool\close-branch.ps1 claude/piano-tool-722271 -Mode Park
  .\tool\close-branch.ps1 claude/annotation-stamps-e1b433 -Mode Merge
  .\tool\close-branch.ps1 tablet-share-test-1 -Mode Discard -ConfirmBranch tablet-share-test-1
#>
[CmdletBinding()]
param(
  [Parameter(Mandatory = $true, Position = 0)][string]$Branch,
  [switch]$Preview,
  [ValidateSet('Park', 'Merge', 'Discard')][string]$Mode,
  [switch]$CommitLeftovers,
  [switch]$SkipChecks,
  [string]$ConfirmBranch,
  [switch]$Json
)

# 'Continue': in PowerShell 5.1, git/fvm/adb writing to stderr would otherwise
# become a terminating error. Failures are checked through $LASTEXITCODE.
$ErrorActionPreference = 'Continue'
$main = Split-Path -Parent $PSScriptRoot
. (Join-Path $PSScriptRoot 'heavy-lock.ps1')
$result = [ordered]@{ branch = $Branch; mode = $Mode; ok = $false; steps = @(); warnings = @(); error = $null }

function Step([string]$Text) { $result.steps += $Text; if (-not $Json) { Write-Host $Text -ForegroundColor Cyan } }
function Invoke-Git([string[]]$GitArgs, [string]$Dir = $main) {
  $out = & git -C $Dir @GitArgs 2>&1
  if ($LASTEXITCODE -ne 0) { throw "git $($GitArgs -join ' ') failed: $($out -join ' ')" }
  return $out
}

function Find-Worktree([string]$Name) {
  $wt = $null; $cur = $null
  foreach ($line in (Invoke-Git @('worktree', 'list', '--porcelain'))) {
    if ($line -like 'worktree *') { $cur = @{ path = ($line.Substring(9) -replace '/', '\'); locked = $false } }
    elseif ($line -like 'branch *' -and $cur) { $cur.branch = $line.Substring(7) -replace '^refs/heads/', '' }
    elseif ($line -like 'locked*' -and $cur) { $cur.locked = $true }
    if ($cur -and $cur.branch -eq $Name) { $wt = $cur }
  }
  return $wt
}

# Files `flutter pub get` rewrites in every checkout. Not anyone's work: never
# counted as leftovers, never committed, dropped on close. main no longer
# tracks them (.gitignore), but branches cut before that still do; this keeps
# their regenerated copies from blocking a merge.
$script:Generated = '^(macos/Flutter/GeneratedPluginRegistrant\.swift|ios/Runner/GeneratedPluginRegistrant\.[hm]|(windows|linux)/flutter/generated_plugin)'

function Assert-OwnCheckout([string]$Dir) {
  # A worktree whose .git file is gone makes git fall through to the enclosing
  # repo, the main checkout, so a status or commit there would hit main's files.
  $top = "$(git -C $Dir rev-parse --show-toplevel 2>$null)".Trim() -replace '/', '\'
  $want = [IO.Path]::GetFullPath($Dir).TrimEnd('\')
  if (-not $top -or [IO.Path]::GetFullPath($top).TrimEnd('\') -ne $want) {
    throw "$Dir is not a working git checkout any more (its .git file is missing). Nothing was changed."
  }
}

function Get-Changed([string]$Dir) {
  Assert-OwnCheckout $Dir
  @(git -C $Dir status --porcelain --untracked-files=all 2>$null | Where-Object { $_ } | ForEach-Object { $_.Substring(3) })
}
function Get-Leftovers([string]$Dir) { @(Get-Changed $Dir | Where-Object { $_ -notmatch $script:Generated }) }
function Get-GeneratedChanges([string]$Dir) { @(Get-Changed $Dir | Where-Object { $_ -match $script:Generated }) }

function Reset-Generated([string]$Dir) {
  $files = Get-GeneratedChanges $Dir
  if (-not $files.Count) { return }
  git -C $Dir checkout -- @files 2>&1 | Out-Null
  git -C $Dir clean -fq -- @files 2>&1 | Out-Null
}

function Stop-Watcher([string]$Dir) {
  Get-ChildItem (Join-Path $Dir 'build\tablet') -Filter '*.status.json' -ErrorAction SilentlyContinue | ForEach-Object {
    try { $s = Get-Content $_.FullName -Raw | ConvertFrom-Json } catch { return }
    if ($s.state -ne 'stopped' -and $s.pid -and (Get-Process -Id $s.pid -ErrorAction SilentlyContinue)) {
      cmd /c "taskkill /PID $($s.pid) /T /F >nul 2>&1"
      Step "Stopped its tablet watcher (pid $($s.pid))."
    }
  }
}

function Remove-OwnTabletCopy([string]$Name) {
  # The branch's own copy (see tool/tablet/common.ps1 Resolve-SlotId); never the shared app.
  $slot = ($Name.ToLower() -replace '[^a-z0-9]', '_').Trim('_')
  if (-not $slot -or $slot -eq 'shared' -or $slot -eq 'main') { return }
  $pkg = "com.encoresheets.encore_sheets.dev.$slot"
  if (-not (Get-Command adb -ErrorAction SilentlyContinue)) { return }
  $installed = @(adb shell pm list packages $pkg 2>$null) -contains "package:$pkg"
  if ($installed) {
    adb uninstall $pkg 2>&1 | Out-Null
    if ($LASTEXITCODE -eq 0) { Step "Uninstalled its own tablet copy ($pkg)." }
  }
}

function Remove-Worktree($Wt) {
  # Worktrees made by the Claude app are locked; closing means removing them anyway.
  # A folder Windows won't delete (an open Claude session or editor still has it
  # as its working directory) is a warning, not a failure: by then the work is
  # safe, so unregister the worktree and carry on.
  $force = if ($Wt.locked) { @('--force', '--force') } else { @('--force') }
  git -C $main worktree remove @force $Wt.path 2>&1 | Out-Null
  if ($LASTEXITCODE -eq 0) { Step "Removed the worktree $($Wt.path)."; return }
  if (Test-Path $Wt.path) { Remove-Item -Recurse -Force $Wt.path -ErrorAction SilentlyContinue }
  # `worktree prune` keeps a worktree whose folder still exists, so drop git's
  # own record of it (.git\worktrees\<name>, found by its gitdir file).
  $admin = Join-Path $main '.git\worktrees'
  Get-ChildItem $admin -Directory -ErrorAction SilentlyContinue | ForEach-Object {
    $gitdir = Join-Path $_.FullName 'gitdir'
    if ((Test-Path $gitdir) -and ((Get-Content $gitdir -Raw).Trim() -replace '/', '\') -like "$($Wt.path)\*") {
      Remove-Item -Recurse -Force $_.FullName
    }
  }
  git -C $main worktree prune 2>&1 | Out-Null
  if (Test-Path $Wt.path) {
    $result.warnings += "Couldn't delete the folder $($Wt.path): something still has it open, probably its Claude session. Delete it after closing that session."
    Step "Unregistered the worktree; its folder is still in use, so it was left behind."
  } else { Step "Removed the worktree $($Wt.path)." }
}

function Save-Leftovers([string]$Dir, [string]$Message) {
  Assert-OwnCheckout $Dir
  Reset-Generated $Dir
  Invoke-Git @('add', '-A') $Dir | Out-Null
  Invoke-Git @('commit', '-q', '-m', $Message) $Dir | Out-Null
  Step "Committed the leftovers: $((Invoke-Git @('rev-parse', '--short', 'HEAD') $Dir))."
}

function Invoke-Checks([string]$Dir) {
  # The one full test run per feature (see CLAUDE.md), behind the machine-wide
  # heavy-job lock so two merges never run test suites side by side.
  $lock = Enter-HeavyLock "checks for $Branch"
  Step 'Running fvm flutter analyze...'
  Push-Location $Dir
  try {
    $out = fvm flutter analyze --no-pub 2>&1
    if ($LASTEXITCODE -ne 0) { throw "Analyze failed: $(($out | Select-Object -Last 5) -join ' ')" }
    Step 'Running fvm flutter test...'
    $out = fvm flutter test --no-pub --reporter compact 2>&1
    if ($LASTEXITCODE -ne 0) { throw "Tests failed: $(($out | Select-Object -Last 5) -join ' ')" }
    Step 'Analyze and tests passed.'
  } finally { Pop-Location; Exit-HeavyLock $lock }
}

try {
  if ($Branch -in 'main', 'master') { throw 'The main branch is not closed this way.' }
  $wt = Find-Worktree $Branch
  $exists = [bool](git -C $main rev-parse --verify --quiet "refs/heads/$Branch")
  if (-not $exists) { throw "There is no branch '$Branch'." }
  $leftovers = if ($wt) { Get-Leftovers $wt.path } else { @() }
  $ahead = [int]"$(git -C $main rev-list --count "main..refs/heads/$Branch")".Trim()
  $result.worktree = if ($wt) { $wt.path } else { $null }
  $result.leftovers = @($leftovers)
  $result.generated = if ($wt) { @(Get-GeneratedChanges $wt.path) } else { @() }
  $result.ahead = $ahead
  $result.merged = $ahead -eq 0

  if ($Preview -or -not $Mode) { $result.ok = $true; $result.mode = 'preview'; return }

  if ($Mode -eq 'Discard' -and $ConfirmBranch -ne $Branch) { throw "Discard needs -ConfirmBranch $Branch." }
  if ($Mode -eq 'Merge' -and $leftovers.Count -and -not $CommitLeftovers) {
    throw "There are $($leftovers.Count) leftover files. Commit them with -CommitLeftovers, or park the branch instead."
  }
  if ($wt) { Stop-Watcher $wt.path }

  switch ($Mode) {
    'Park' {
      if ($wt -and $leftovers.Count) { Save-Leftovers $wt.path "WIP: leftovers saved when parking $Branch" }
      if ($wt) { Remove-Worktree $wt }
      Step "Kept the branch $Branch."
    }
    'Merge' {
      if ($wt -and $leftovers.Count) { Save-Leftovers $wt.path "Leftover changes committed when closing $Branch" }
      $ahead = [int]"$(git -C $main rev-list --count "main..refs/heads/$Branch")".Trim()
      if ($ahead -gt 0) {
        if ($wt -and -not $SkipChecks) { Invoke-Checks $wt.path }
        $current = "$(git -C $main branch --show-current)".Trim()
        if ($current -ne 'main') { throw "The main checkout is on '$current', not main." }
        & git -C $main merge --no-ff --no-edit "refs/heads/$Branch" 2>&1 | Out-Null
        if ($LASTEXITCODE -ne 0) {
          git -C $main merge --abort 2>&1 | Out-Null
          throw 'The merge had conflicts (or main has uncommitted changes in the same files). Nothing was merged.'
        }
        Step "Merged into main: $((Invoke-Git @('rev-parse', '--short', 'HEAD')))."
      } else { Step 'Already in main.' }
      if ($wt) { Remove-Worktree $wt }
      Invoke-Git @('branch', '-d', $Branch) | Out-Null
      Step "Deleted the branch $Branch."
    }
    'Discard' {
      if ($wt) { Remove-Worktree $wt }
      Invoke-Git @('branch', '-D', $Branch) | Out-Null
      Step "Deleted the branch $Branch and $($leftovers.Count) leftover files."
    }
  }
  Remove-OwnTabletCopy $Branch
  $result.ok = $true
} catch {
  $result.error = "$($_.Exception.Message)"
  if (-not $Json) { Write-Host $result.error -ForegroundColor Red }
} finally {
  if ($Json) { $result | ConvertTo-Json -Depth 4 -Compress | Write-Output }
  elseif ($result.mode -eq 'preview') {
    Write-Host "Worktree: $($result.worktree)"; Write-Host "Commits not in main: $($result.ahead)"
    Write-Host "Leftovers: $($result.leftovers.Count)"; $result.leftovers | ForEach-Object { Write-Host "  $_" }
  }
  if (-not $result.ok) { exit 1 }
}
