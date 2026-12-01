# Checkout details for tool/tablet.ps1: which code a slot's app was built
# from, and how the slot looks on the tablet. Dot-sourced; not meant to be
# run directly.

function Get-CheckoutInfo([string]$Root) {
  # Branch, short commit, uncommitted changes and folder of one checkout.
  $branch = "$(git -C $Root branch --show-current 2>$null)".Trim()
  $commit = "$(git -C $Root rev-parse --short HEAD 2>$null)".Trim()
  $changes = @(git -C $Root status --porcelain 2>$null)
  return [pscustomobject]@{
    root     = $Root
    worktree = Split-Path -Leaf $Root
    branch   = $branch
    commit   = $commit
    dirty    = $changes.Count -gt 0
  }
}

function Get-SlotLabel([string]$Slot, [string]$Root) {
  # The launcher name: what tells this slot apart comes first, since
  # launchers cut long names. Agent branches drop their "claude/" prefix.
  $name = $Slot
  if (-not $name) { $name = "$(git -C $Root branch --show-current 2>$null)".Trim() }
  if (-not $name) { $name = Split-Path -Leaf $Root }
  $name = $name -replace '^claude/', ''
  # [char] keeps this file ASCII: PowerShell 5.1 reads BOM-less scripts as ANSI.
  return "$name $([char]0x00B7) Encore"
}

# Distinct, readable on the dark UI and on the launcher. Amber is the app's
# own colour, so it's left out.
$script:SlotColors = @(
  '#4FC3F7', '#81C784', '#E57373', '#BA68C8', '#4DB6AC',
  '#F06292', '#9575CD', '#AED581', '#FF8A65', '#7986CB'
)

function Get-SlotColor([string]$SlotId) {
  # A steady colour per slot (FNV-1a of the slot id).
  [uint64]$h = 2166136261
  foreach ($c in $SlotId.ToCharArray()) {
    $h = (($h -bxor [uint64][int]$c) * 16777619) % 4294967296
  }
  return $script:SlotColors[[int]($h % [uint64]$script:SlotColors.Count)]
}

function Get-BuildInfoValues($Ctx, [string]$Kind) {
  # What the app shows in its build badge and Settings › Advanced options.
  $info = Get-CheckoutInfo $Ctx.Root
  return [ordered]@{
    slot     = $Ctx.SlotId
    branch   = $info.branch
    commit   = $info.commit
    dirty    = "$($info.dirty)".ToLower()
    worktree = $info.worktree
    loadedAt = (Get-Date).ToString('o')
    kind     = $Kind
    color    = $Ctx.Color
  }
}

function Get-DartDefineArgs($Ctx, [string]$Kind) {
  # Starting values, for a fresh launch. Hot reloads keep dart-defines, so
  # the watcher sends fresh ones after each reload (Send-BuildInfo).
  $v = Get-BuildInfoValues $Ctx $Kind
  $out = @()
  foreach ($k in $v.Keys) {
    $out += "--dart-define=ENCORE_BUILD_$($k.ToUpper())=$($v[$k])"
  }
  return $out
}
