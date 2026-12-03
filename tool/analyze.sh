#!/usr/bin/env sh
# Runs `fvm flutter analyze <args>` one at a time across every checkout and
# worktree on this machine, so parallel agents queue instead of each starting
# its own analysis server. Runs at low priority. Examples:
#   tool/analyze.sh                        # whole project
#   tool/analyze.sh lib/features/reader    # just what you touched
lock="${TMPDIR:-/tmp}/encore-sheets-analyze.lock"
waited=
# mkdir is atomic: whoever creates the directory holds the lock.
until mkdir "$lock" 2>/dev/null; do
  holder=$(cat "$lock/pid" 2>/dev/null)
  if [ -n "$holder" ] && ! kill -0 "$holder" 2>/dev/null; then
    # The holder died without releasing; clear its stale lock.
    rm -rf "$lock"
    continue
  fi
  if [ -z "$waited" ]; then
    echo 'Another analyze run is in progress; waiting for it to finish...'
    waited=1
  fi
  sleep 2
done
echo $$ > "$lock/pid"
trap 'rm -rf "$lock"' EXIT
trap 'exit 130' INT TERM
nice -n 10 fvm flutter analyze "$@"
