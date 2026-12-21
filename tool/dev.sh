#!/usr/bin/env sh
# Runs `fvm flutter <args>` with the git branch, commit and build time
# stamped in, so the build badge and Support popup show which build a
# device runs. From a git worktree, Android builds install as a separate
# app named after the worktree folder. Cloud sign-in ids come from the
# repo's GitHub Actions variables (ENCORE_*, read with gh); without gh or
# offline the build runs with the cloud services hidden. Examples:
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
ios_icloud="$(git rev-parse --show-toplevel)/ios/Flutter/ICloud.xcconfig"
mac_icloud="$(git rev-parse --show-toplevel)/macos/Runner/Configs/ICloud.xcconfig"
ios_share="$(git rev-parse --show-toplevel)/ios/Flutter/Share.xcconfig"
ios_widget="$(git rev-parse --show-toplevel)/ios/Flutter/Widget.xcconfig"
rm -f "$ios_icloud" "$mac_icloud" "$ios_share" "$ios_widget"
# Cloud ids (Dropbox, Google Drive, OneDrive): names only are printed.
# CI, whose token can't read variables, passes them in ENCORE_IDS instead.
cloud=${ENCORE_IDS:-}
if [ -z "$cloud" ] && command -v gh >/dev/null 2>&1; then
  cloud=$(gh variable list --json name,value \
    --jq '.[] | select(.name | startswith("ENCORE_")) | "\(.name)=\(.value)"' \
    2>/dev/null) || cloud=
fi
if [ -n "$cloud" ]; then
  names=
  while IFS= read -r v; do
    set -- "$@" --dart-define="$v"
    names="$names${names:+, }${v%%=*}"
    # iOS sign-in returns to the reversed Google client id (Info.plist).
    case "$v" in
      ENCORE_GOOGLE_ID=?*)
        reversed=$(printf '%s' "${v#*=}" |
          awk -F. '{ for (i = NF; i > 0; i--) printf "%s%s", $i, (i > 1 ? "." : "") }')
        printf 'GOOGLE_REVERSED_CLIENT_ID=%s\n' "$reversed" \
          > "$(git rev-parse --show-toplevel)/ios/Flutter/Google.xcconfig" ;;
      # Backups in iCloud: signed with its entitlements (docs/icloud-backup.md).
      ENCORE_ICLOUD=true)
        swift='OTHER_SWIFT_FLAGS=$(inherited) -D ENCORE_ICLOUD'
        printf '%s\n' 'CODE_SIGN_ENTITLEMENTS=Runner/ICloud.entitlements' \
          "$swift" > "$ios_icloud"
        printf '%s\n' 'ENCORE_ENTITLEMENTS=ICloud' "$swift" > "$mac_icloud" ;;
      # The share extension on iPad (docs/share-extension.md).
      ENCORE_SHARE=true)
        printf '%s\n' 'ENCORE_SHARE=YES' > "$ios_share" ;;
      # The home screen widget on iPad (docs/setlist-widget.md).
      ENCORE_WIDGET=true)
        printf '%s\n' 'ENCORE_WIDGET=YES' > "$ios_widget" ;;
    esac
  done <<EOF
$cloud
EOF
  # The app has one entitlements file, which names everything that's on.
  # (ICloud.xcconfig is the app's alone; the extensions have their own.)
  # Share.entitlements is the app group, which both extensions use.
  if [ -f "$ios_share" ] || [ -f "$ios_widget" ]; then
    entitlements=Share
    [ -f "$ios_icloud" ] && entitlements=ICloudShare
    printf '%s\n' "CODE_SIGN_ENTITLEMENTS=Runner/$entitlements.entitlements" \
      >> "$ios_icloud"
  fi
  echo "Cloud ids: $names"
else
  echo "Cloud ids: none (gh not signed in, offline, or no ENCORE_* variables)"
fi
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
