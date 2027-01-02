# Making a release

One workflow, **Release** (`.github/workflows/release.yml`), builds every app
from the newest `main`, all with the same version and build number.

For an agent asked for a new release:

1. `git fetch origin --tags`, find the last release (`gh release list`) and
   read what was merged since: `git log <last tag>..origin/main --merges`.
   If nothing users notice has changed, say so.
2. Run `node tool/l10n/check_translations.mjs --since <last tag>`. The
   release refuses to start while a string isn't translated. If it lists any,
   translate them (`lib/l10n/README.md`), look again at the ones whose English
   changed, and merge that to `main` first.
3. Suggest the next version and the notes, and wait for the user to approve
   both. Start nothing before that.
   - Version: the next beta of the version being worked on
     (0.9.0-beta.5 → 0.9.0-beta.6). Once that version is out as a final
     release, start 0.9.1 when there are only fixes and 0.10.0 when there is
     something new.
   - Notes: a few short bullets in plain words about what users will see,
     with the names the app uses. No internal work, no pull request titles.
4. Put the approved notes in a file outside the repository and start it:

       gh workflow run release.yml --ref main -f version=0.9.0-beta.6 -F notes=@notes.md

5. When it ends, check the release page has the notes, the `.apk`, the `.exe`
   and the `.dmg`, and that https://encoresheets.com/download/windows,
   `/download/mac` and `/download/android` lead to that page, then give the user its link. If it failed, say which part, why,
   and what has already gone out.

What the workflow does, in order:

1. Checks the version, and that every string is translated into every
   language. Strings whose English changed since the last release, but not
   their translation, only give a warning.
2. Builds the Android app, signed with the release key, and the Windows
   installer, which it also installs, starts and removes again. Beside them it
   builds the Mac app, signs it, has Apple notarize it and starts it.
3. Only when Android and Windows work, builds the iPad and iPhone app, sends
   it to TestFlight and waits until Apple has accepted it.
4. Sends the Android app to Google Play's internal testing track, with as many
   of the notes as fit in Play's 500 characters, leaving out points that name
   Windows, Mac, iPad, iPhone or TestFlight. Beside that, tags the commit
   and makes a GitHub pre-release with the notes, the `.apk` and the Windows
   and Mac installers.
5. Publishes the website again, whose download buttons lead to the newest
   release that has the file. Changing or deleting a release by hand does too.

The Mac app doesn't hold up the others: if it failed, often because GitHub had
no Mac free, the release goes out without it and the website keeps the older
one. Choose Re-run failed jobs to add it to the same release.

Google Play doesn't hold up the others either: if it failed, choose Re-run
failed jobs, or upload the `.aab` from the run's artifact **google-play** in
Play Console.

Not automatic yet: Google Play's other tracks (move a build there in Play
Console), final versions and the Microsoft Store.

A pull request that changes the workflow, `windows/`, `macos/` or `android/`
runs the version check and the builds of step 2 only, and publishes nothing. (Apple does get the Mac app to
notarize, which shows it to no one.)

# iPad and iPhone

When Apple rejects a build, it emails the reason to the App Store Connect
account. Raise the beta number for the next one: Apple never takes the same
build number twice. If only the last step failed (the GitHub release), choose
Re-run failed jobs instead.

When a run ends with "not acquired by Runner", GitHub had no Mac free: start it
again. Until April 2027 `-f runner=macos-26-intel` also works, and is often free
sooner. After that Apple only takes builds made with Xcode 27, which only the
`xcode-27` runner has: then remove the other two from the workflow.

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

# Android

To make a release build yourself, from the repository, with the release key's
folder:

    tool/dev.ps1 build apk --release --build-name=0.9.0 --build-number=90001 --android-project-arg=releaseKey="$HOME\.encore-sheets-signing"

(`tool/dev.sh` on macOS, with `$HOME/.encore-sheets-signing`.) For Google
Play, build an `appbundle` instead of an `apk`. The APK on GitHub is built with
`--target-platform android-arm64 --android-project-arg=downloadApk=true` too,
which keeps it small: 64-bit ARM only, native code compressed.

Number builds as above:
Android only installs an update whose number isn't lower. Without
`releaseKey`, a release build is signed with the debug key and is only for
your own devices; Android won't install one over the other.

The folder holds `encore-release.p12` (alias `encore`) and `password.txt`.
Keep a backup: Android only takes updates signed with the same key. The
GitHub Actions secrets `ANDROID_RELEASE_KEYSTORE` (the file, base64) and
`ANDROID_RELEASE_PASSWORD` hold the same two, for the workflow.

The key is registered for `com.encoresheets.encoreSheets` in Play Console ›
Android developer verification, and Google Play uses it both to check uploads
and to sign what people install. Its SHA-256 fingerprint:

    64:EE:FD:D7:3A:FD:79:FB:32:4E:7D:63:D6:97:0A:EA:C1:F8:E7:B3:C0:6C:1A:11:C2:21:5E:54:FB:7E:80:4E

`GOOGLE_PLAY_SERVICE_ACCOUNT` is the key (JSON) of the service account
`play-release` in the Google Cloud project "Encore Sheets". In Play Console it
may release to testing tracks only, and `tool/google_play.mjs` uses just the
internal one. Who gets those builds: Test and release › Internal testing ›
Testers.

# Windows

To make the installer yourself, with Inno Setup 6 and Visual Studio:

    tool/dev.ps1 build windows --release --build-name=0.9.0 --build-number=90006
    tool/windows/installer.ps1 -Version 0.9.0-beta.6

It installs for the current user, without an administrator, and a newer one
installs over it. It isn't signed, so Windows warns that the publisher is
unknown. Uninstalling leaves the library.

# Mac

`tool/mac/installer.sh` makes the `.dmg`, for Apple silicon only. Its GitHub
Actions secrets, beside the App Store Connect key above:

- `APPLE_DEVELOPER_ID_P12`, `APPLE_DEVELOPER_ID_P12_PASSWORD`: the Developer ID
  Application certificate with its key (base64), and its password. Only the
  account's Account Holder can make one.
- `APPLE_PROFILE_MAC`: the Developer ID profile of the app (base64), which
  iCloud needs.

The certificate ends on 2028-01-31. Before then, make a new one and a new
profile with it, and set the three secrets again. Apps already downloaded keep
working.
