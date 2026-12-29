# Test builds for iPad and iPhone

    gh workflow run testflight.yml -f version=0.9.0-beta.1

or Actions › **iPad and iPhone test build** › Run workflow. It builds `main`,
uploads to TestFlight, waits until Apple has accepted the build, then tags
the commit `v0.9.0-beta.1` as a GitHub pre-release. When Apple rejects a
build, it emails the reason to the App Store Connect account. For the next build, raise the beta number: Apple
never takes the same build number twice.

When a run ends with "not acquired by Runner", GitHub had no Mac free: start it
again with `-f runner=macos-26-intel`. From April 2027 Apple only takes builds
made with Xcode 27: move `runner` in the workflow to a macOS image that has it.

The build number comes from the version: 0.9.0-beta.1 is 90001, and 90099 is
kept for 0.9.0 itself.

## Testers

In App Store Connect › Encore Sheets › TestFlight. The internal group
**Internal** gets every build by itself; its members must be users of the App
Store Connect account. Anyone else goes in an external group, whose first
build of each version Apple reviews. A build stops working after 90 days.

## What it uses

The app id is `com.encoresheets.encoreSheets`. GitHub Actions secrets:

- `APPLE_DISTRIBUTION_P12`, `APPLE_DISTRIBUTION_P12_PASSWORD`: the Apple
  Distribution certificate with its key (base64), and its password.
- `APPLE_PROVISIONING_PROFILE`, `APPLE_PROFILE_SHARE`, `APPLE_PROFILE_WIDGET`:
  the App Store profiles of the app, the share extension and the widget
  (base64). Changing what an app id may do makes its profile invalid: open it
  in the developer account, Edit › Generate, and set the secret again.
- `APPLE_API_KEY_P8`: the App Store Connect API key, role App Manager.
- `ENCORE_IDS`: a copy of the `ENCORE_*` variables, which the workflow can't
  read without showing them in its public log. After changing a variable,
  copy them again:

      gh variable list --json name,value --jq '.[] | select(.name | startswith("ENCORE_")) | select(.name != "ENCORE_CLOUDFLARE_ACCOUNT_ID") | "\(.name)=\(.value)"' | gh secret set ENCORE_IDS

Variables: `APPLE_API_KEY_ID`, `APPLE_API_ISSUER_ID`, `APPLE_TEAM_ID`.

## Every year

The certificate and the profiles end on 2027-12-21. Before then, in
developer.apple.com › Certificates, Identifiers & Profiles, make a new Apple
Distribution certificate and three new App Store profiles with it (app, share
extension, widget), and set the five secrets again. Builds already in TestFlight keep working.

## The share extension, widget and iCloud

The variables `ENCORE_SHARE`, `ENCORE_WIDGET` and `ENCORE_ICLOUD` turn these
on with `true`; copy the variables to `ENCORE_IDS` afterwards. `tool/dev.sh`
then writes the xcconfig files that sign them and put them in the app, also
for a build on your own Mac: choose the team in Xcode if it asks. Off, a build
is signed without them.

In the Apple Developer account they use:

- the app group `group.com.encoresheets.encoreSheets`, on all three app ids:
  the app, `com.encoresheets.encoreSheets.ShareExtension` and
  `com.encoresheets.encoreSheets.SetlistWidget`;
- the iCloud container `iCloud.com.encoresheets.encoreSheets`, on the app.

# Android release builds

From the repository, with the release key's folder:

    tool/dev.ps1 build apk --release --build-name=0.9.0 --build-number=90001 --android-project-arg=releaseKey="$HOME\.encore-sheets-signing"

(`tool/dev.sh` on macOS, with `$HOME/.encore-sheets-signing`.) For Google
Play, build an `appbundle` instead of an `apk`. Number builds as above:
Android only installs an update whose number isn't lower. Without
`releaseKey`, a release build is signed with the debug key and is only for
your own devices; Android won't install one over the other.

The folder holds `encore-release.p12` (alias `encore`) and `password.txt`.
Keep a backup: Android only takes updates signed with the same key. The
GitHub Actions secrets `ANDROID_RELEASE_KEYSTORE` (the file, base64) and
`ANDROID_RELEASE_PASSWORD` hold the same two; no workflow uses them yet.

The key is registered for `com.encoresheets.encoreSheets` in Play Console ›
Android developer verification, and Google Play uses it both to check uploads
and to sign what people install. Its SHA-256 fingerprint:

    64:EE:FD:D7:3A:FD:79:FB:32:4E:7D:63:D6:97:0A:EA:C1:F8:E7:B3:C0:6C:1A:11:C2:21:5E:54:FB:7E:80:4E
