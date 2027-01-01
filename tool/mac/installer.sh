#!/usr/bin/env bash
# Makes the Mac installer, build/installer/EncoreSheets-<version>-mac.dmg, from
# an unsigned release build: signs the app with the Developer ID certificate,
# puts it in a disk image and has Apple notarize it, so Macs open it without a
# warning. For the Release workflow, with its secrets (docs/releasing.md):
#   FLUTTER_XCODE_CODE_SIGNING_ALLOWED=NO tool/dev.sh build macos --release
#   tool/mac/installer.sh 0.9.0-beta.7
set -euo pipefail
version=$1
: "${P12:?}" "${P12_PASSWORD:?}" "${PROFILE:?}" "${API_KEY:?}"
: "${API_KEY_ID:?}" "${API_ISSUER_ID:?}" "${TEAM_ID:?}"
cd "$(dirname "$0")/../.."
bundle_id=com.encoresheets.encoreSheets
work=$(mktemp -d)
keychain="$work/signing.keychain-db"
trap 'security delete-keychain "$keychain" 2>/dev/null || true; rm -rf "$work"' EXIT

echo "Certificate"
keychain_password=$(openssl rand -hex 24)
printf '%s' "$P12" | base64 --decode > "$work/cert.p12"
security create-keychain -p "$keychain_password" "$keychain"
security set-keychain-settings -lut 7200 "$keychain"
security unlock-keychain -p "$keychain_password" "$keychain"
security import "$work/cert.p12" -P "$P12_PASSWORD" -f pkcs12 -k "$keychain" \
  -T /usr/bin/codesign
# Apple's own certificate between ours and its root, which not every Mac has.
# It fails when it came with ours; find-identity below checks they're valid.
curl -fsS --retry 3 -o "$work/g2.cer" \
  https://www.apple.com/certificateauthority/DeveloperIDG2CA.cer
security import "$work/g2.cer" -k "$keychain" || true
security set-key-partition-list -S apple-tool:,apple: -s \
  -k "$keychain_password" "$keychain" > /dev/null
security list-keychains -d user -s "$keychain" login.keychain-db
identity=$(security find-identity -v -p codesigning "$keychain" |
  awk '/Developer ID Application/ { print $2; exit }')
[ -n "$identity" ] || { echo "::error::No valid Developer ID certificate"; exit 1; }

echo "App"
mkdir "$work/image"
app="$work/image/Encore Sheets.app"
ditto build/macos/Build/Products/Release/encore_sheets.app "$app"
printf '%s' "$PROFILE" | base64 --decode > "$app/Contents/embedded.provisionprofile"
security cms -D -i "$app/Contents/embedded.provisionprofile" > "$work/profile.plist"
id=$(/usr/libexec/PlistBuddy \
  -c 'Print :Entitlements:com.apple.application-identifier' "$work/profile.plist")
if [ "$id" != "$TEAM_ID.$bundle_id" ]; then
  echo "::error::APPLE_PROFILE_MAC is for ${id#*.}"
  exit 1
fi
# What Xcode adds by itself when it signs: who the app is, for iCloud.
entitlements="$work/app.entitlements"
if [ -f macos/Runner/Configs/ICloud.xcconfig ]; then
  cp macos/Runner/ICloudRelease.entitlements "$entitlements"
  /usr/libexec/PlistBuddy \
    -c "Add :com.apple.application-identifier string $id" \
    -c "Add :com.apple.developer.team-identifier string $TEAM_ID" \
    -c 'Add :com.apple.developer.icloud-container-environment string Production' \
    "$entitlements"
else
  cp macos/Runner/Release.entitlements "$entitlements"
fi
xattr -cr "$app"
sign() { codesign --force --timestamp --options runtime --sign "$identity" --keychain "$keychain" "$@"; }
# From the inside out: signing something seals what is in it.
while IFS= read -r -d '' part; do
  sign "$part"
done < <(find "$app/Contents" -depth \
  \( -name '*.framework' -o -name '*.dylib' -o -name '*.xpc' -o -name '*.appex' \) \
  ! -type l -print0)
sign --entitlements "$entitlements" "$app"
codesign --verify --deep --strict --verbose=2 "$app"

echo "Disk image"
ln -s /Applications "$work/image/Applications"
mkdir -p build/installer
dmg="build/installer/EncoreSheets-$version-mac.dmg"
# "Resource busy" now and then, on GitHub's Macs.
for try in 1 2 3; do
  hdiutil create -volname "Encore Sheets" -srcfolder "$work/image" \
    -fs HFS+ -format UDZO -ov "$dmg" && break
  [ "$try" != 3 ] || exit 1
  sleep 10
done
codesign --timestamp --sign "$identity" --keychain "$keychain" "$dmg"

echo "Notarize"
printf '%s\n' "$API_KEY" > "$work/key.p8"
apple=(--key "$work/key.p8" --key-id "$API_KEY_ID" --issuer "$API_ISSUER_ID")
xcrun notarytool submit "$dmg" "${apple[@]}" --wait --timeout 45m \
  --output-format json > "$work/result.json" || true
cat "$work/result.json"; echo
if [ "$(plutil -extract status raw "$work/result.json" || true)" != Accepted ]; then
  submission=$(plutil -extract id raw "$work/result.json" || true)
  [ -z "$submission" ] || xcrun notarytool log "$submission" "${apple[@]}" || true
  echo "::error::Apple didn't notarize the Mac app"
  exit 1
fi
xcrun stapler staple "$dmg"
