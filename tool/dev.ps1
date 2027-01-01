# Runs `fvm flutter <args>` with the git branch, commit and build time
# stamped in, so the build badge and Support popup show which build a
# device runs. From a git worktree, Android builds install as a separate
# app named after the worktree folder. Cloud sign-in ids come from the
# repo's GitHub Actions variables (ENCORE_*, read with gh); without gh or
# offline the build runs with the cloud services hidden. Examples:
#   tool/dev.ps1 run -d <tablet-id>
#   tool/dev.ps1 build apk
$commit = (git rev-parse --short HEAD).Trim()
if (git status --porcelain) { $commit = "$commit+dirty" }
$branch = (git rev-parse --abbrev-ref HEAD).Trim()
$time = Get-Date -Format 'yyyy-MM-dd HH:mm'
$extra = @(
  "--dart-define=GIT_COMMIT=$commit",
  "--dart-define=GIT_BRANCH=$branch",
  "--dart-define=BUILD_TIME=$time"
)
# Cloud ids (Dropbox, Google Drive, OneDrive): names only are printed.
# CI, whose token can't read variables, passes them in ENCORE_IDS instead.
$cloud = @()
if ($env:ENCORE_IDS) {
  $cloud = @($env:ENCORE_IDS -split '\r?\n' | Where-Object { $_ -like 'ENCORE_*' })
} elseif (Get-Command gh -ErrorAction SilentlyContinue) {
  # Parsed here, not with --jq: Windows PowerShell drops quotes in it.
  $json = gh variable list --json name,value 2>$null
  if ($LASTEXITCODE -eq 0 -and $json) {
    $cloud = @((($json -join "`n") | ConvertFrom-Json) |
      Where-Object { $_.name -like 'ENCORE_*' } |
      ForEach-Object { "$($_.name)=$($_.value)" })
  }
}
if ($cloud.Count -gt 0) {
  $extra += $cloud | ForEach-Object { "--dart-define=$_" }
  Write-Host "Cloud ids: $(($cloud | ForEach-Object { $_.Split('=')[0] }) -join ', ')"
} else {
  Write-Host 'Cloud ids: none (gh not signed in, offline, or no ENCORE_* variables)'
}
# A linked worktree has its own git dir, apart from the shared one.
$gitDir = (Resolve-Path (git rev-parse --git-dir)).Path
$commonDir = (Resolve-Path (git rev-parse --git-common-dir)).Path
$android = $args[0] -eq 'run' -or
  ($args[0] -eq 'build' -and $args[1] -in 'apk', 'appbundle')
if ($android -and $gitDir -ne $commonDir) {
  $name = Split-Path -Leaf (git rev-parse --show-toplevel)
  $extra += "--android-project-arg=worktree=$name"
}
fvm flutter @args @extra
exit $LASTEXITCODE
