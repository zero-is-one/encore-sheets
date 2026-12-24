# Files from other apps on iPad and Mac

Written on Windows and not tested on a device yet. The TestFlight builds
compile the iPad parts; the Mac part has never been compiled. Opening files
with the app needs no setup. The share extension (Encore
Sheets in the iPad share sheet, for several files at once, and for photos)
is off until the steps below are done, and a build without it is signed as
before.

## Turn the share extension on

1. In the Apple Developer account, open Identifiers and add the app group
   `group.com.encoresheets.encoreSheets`. Enable **App Groups** with it on
   the app id `com.encoresheets.encoreSheets`, and add a second app id
   `com.encoresheets.encoreSheets.ShareExtension` with the same group.
2. Build with `ENCORE_SHARE=true`. `tool/dev.sh` reads it from the repo's
   GitHub Actions variables, like the other `ENCORE_*` ids, and writes the
   xcconfig files that sign the extension, put it in the app, and switch
   the app's entitlements (with iCloud's, when that is on too).
3. Choose the signing team in Xcode for both Runner and ShareExtension if
   it asks.

## Where things are

- `lib/features/import/incoming/`: the Dart side, for every platform.
- `ios/Runner/IncomingFiles.swift`, `macos/Runner/IncomingFiles.swift`:
  files opened with the app (and dropped on the Mac window).
- `ios/ShareExtension/`: the extension. It leaves files in the app group's
  folder; the app takes them when it next comes forward, as an extension
  can't open its app. Its few texts are in English only.
- `Info.plist` of each app: the kinds of file it opens. Keep them in step
  with `ImportKind.importable`, `windows/runner/incoming_files.cpp` and
  `AndroidManifest.xml`.

## Test

1. A build without `ENCORE_SHARE` still builds, signs and runs, and holds no
   `PlugIns/ShareExtension.appex`.
2. iPad: in Files, share a PDF and choose Encore Sheets, with the app
   closed, open, and open with a score window beside it. The import settings
   show in the main window each time.
3. iPad: the same for a PDF still in iCloud, and for an .encorescore file.
4. iPad: `encore://` links still open their score.
5. With the extension on: share three PDFs from Files, and two photos from
   Photos. Open the app: one import with all of them.
6. Mac: Finder › Open With, with the app closed and open; drop several PDFs
   on the window and on the Dock icon.
