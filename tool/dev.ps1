# Runs `fvm flutter <args>` with the git branch, commit and build time
# stamped in, so the build badge and Support popup show which build a
# device runs. From a git worktree, Android builds install as a separate
# app named after the worktree folder. Examples:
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
