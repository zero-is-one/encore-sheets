# Screenshots

One tool draws every screenshot we publish, from the app's own screens with a
made-up library. No device or emulator is needed. After the UI changes, run:

    fvm flutter test tool/screenshots/screenshots_test.dart

Add `--name` for only some of them: `--name website`, `--name ios`,
`--name android`, `--name "ios ipad-13"` or `--name 04-setlists`.

Then open `build/screenshots/index.html` to look them all over.

| Group | Goes to | Then |
|---|---|---|
| `website` | `website/images/` | commit them |
| `ios` | `build/screenshots/ios/<device>/` | upload in App Store Connect |
| `android` | `build/screenshots/android/<device>/` | upload in Play Console |

## Changing things

- `devices.dart`: the sizes. A new store size is one more `Device`.
- `shots.dart`: the pictures, and the markings drawn on the page. A new `Shot`
  in `storeShots` is taken on every store device. The App Store takes ten
  pictures and Google Play eight: `android: false` leaves one out of Play
  (now Ensemble and Backup).
- `sample_library.dart`: the scores and setlists they show. Keep to old music:
  everyone sees these titles.

## Good to know

- They leave out the phone's status bar (time, battery).
- **iPhone Duo:** uploading these puts a badge on the App Store page saying the
  app is optimized for it. Apple counts apps built with the iOS 27.1 SDK or
  later, so upload them only once ours is and has been tried there.
- Google Play also wants a 1024 × 500 feature graphic, which this doesn't make.

## Titles (captions): not on the pictures yet

Each shot has a title in `shots.dart` (`Shot.title`), such as "Annotate with
your stylus". For now the pictures are plain app screens, and the titles
show only under them on the overview page. They can be drawn on later, as a
headline above each screen: do it in `_draw` in `screenshots_test.dart`, so
every device gets them, and keep each picture at its exact store size.
