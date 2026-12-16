# Backups in iCloud (iPad, Mac)

Written on Windows: the Swift and Xcode parts have never been compiled or
run. They are off until the steps below are done, and a build without them
is signed as before.

## Turn it on

1. In the Apple Developer account, open Identifiers › the app id
   `com.encoresheets.encoreSheets`, enable **iCloud** (with CloudKit/iCloud
   Documents) and add the container `iCloud.com.encoresheets.encoreSheets`.
2. Build with `ENCORE_ICLOUD=true`. `tool/dev.sh` reads it from the repo's
   GitHub Actions variables, like the other `ENCORE_*` ids, and writes the
   two `ICloud.xcconfig` files that switch the entitlements and compile
   the Swift code in. To try it on
   one Mac first, write those files by hand (see `tool/dev.sh`) and pass
   `--dart-define=ENCORE_ICLOUD=true` to the build.
3. Choose the signing team in Xcode if it asks.

## Where things are

- `ios/Runner/ICloudFolder.swift`: the folder, for both iPad and Mac.
- `lib/features/backup/cloud/icloud_drive.dart`: the Dart side.
- `ios/Runner/ICloud.entitlements`, `macos/Runner/ICloud*.entitlements`.

The folder is private to the app: it doesn't show in the Files app, only
under Settings › iCloud › Manage storage.

## Test

On a device signed in to iCloud, with a library of a few real PDFs:

1. A build without `ENCORE_ICLOUD` still builds, signs and runs.
2. Tools › Backup › Add a place lists iCloud Drive. Choosing it makes the first backup,
   and the card says it's done only after the uploads are.
3. Pause during the first backup, then Resume: it finishes.
4. Change one score and back up again: only a little is uploaded.
5. Delete the app and install it again (or use a second device on the same
   Apple account). The welcome screen finds the backup by itself within
   about half a minute, and restoring brings back scores and markings.
6. Open a score while its PDF is still downloading: it comes first.
7. Turn off iCloud Drive in Settings: Backup says so. Turn it on: Try again
   works.
8. Airplane mode during a backup: it fails, then catches up later.
9. Full iCloud storage: Backup says it's full.
10. Back up from two devices: both are listed under Restore, the other with its device's name.

When it works, add iCloud to the user guide (`website/guide/src/14-sync.md`)
and the privacy page.
