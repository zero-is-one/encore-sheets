#!/usr/bin/env sh
# Runs `fvm flutter <args>` with the git branch, commit and build time
# stamped in, so the build badge and Support popup show which build a
# device runs. From a git worktree, Android builds install as a separate
# app named after the worktree folder. Examples:
#   tool/dev.sh run -d <tablet-id>
#   tool/dev.sh build ipa
set -e
commit=$(git rev-parse --short HEAD)
[ -n "$(git status --porcelain)" ] && commit="$commit+dirty"
branch=$(git rev-parse --abbrev-ref HEAD)
set -- "$@" \
  --dart-define="GIT_COMMIT=$commit" \
  --dart-define="GIT_BRANCH=$branch" \
  --dart-define="BUILD_TIME=$(date '+%Y-%m-%d %H:%M')"
# A linked worktree has its own git dir, apart from the shared one.
git_dir=$(cd "$(git rev-parse --git-dir)" && pwd -P)
common_dir=$(cd "$(git rev-parse --git-common-dir)" && pwd -P)
case "$1 $2" in
  run\ * | "build apk" | "build appbundle") android=1 ;;
  *) android= ;;
esac
if [ -n "$android" ] && [ "$git_dir" != "$common_dir" ]; then
  set -- "$@" "--android-project-arg=worktree=$(basename "$(git rev-parse --show-toplevel)")"
fi
exec fvm flutter "$@"
