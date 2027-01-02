# Screenshots

One tool draws every screenshot we publish, from the app's own screens with a
made-up library. No device or emulator is needed. After the UI changes, run:

    fvm flutter test tool/screenshots/screenshots_test.dart

Add `--name` for only some of them: `--name website`, `--name ios`,
`--name android`, `--name "ios ipad-13"` or `--name 04-setlists`.

For the store pictures in another language, add `--dart-define=language=de`
(or `es`, `fr`, `pt`). They go to `build/screenshots/<language>/`.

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
- `framing.dart`: the frame and title around each store picture, and the
  banners: Google Play's feature graphic, and the App Store's header and
  search results pictures.
- `words.dart`: the titles, setlist names and handwritten note, in each
  language. For another language, add it there.
- `sample_library.dart`: the scores and setlists they show. Keep to old music:
  everyone sees these titles.

## Good to know

- They leave out the phone's status bar (time, battery).
- **iPhone Duo:** uploading these puts a badge on the App Store page saying the
  app is optimized for it. Apple counts apps built with the iOS 27.1 SDK or
  later, so upload them only once ours is and has been tried there.
- `android/feature-graphic.png` is the 1024 × 500 banner Google Play asks for:
  `--name feature` draws only that. Play has no separate picture for search
  results: it picks from the feature graphic and the screenshots.
- `ios/header.png` (3840 × 1646) and `ios/search-results.png` (3840 × 2560) go
  to App Store Connect, **Header and Search Results**, each in its own tab:
  `--name "ios header"`, `--name "ios search"`. Apple crops them on each
  device and only promises to show the middle (`safeArea` in `framing.dart`),
  so check them with its **Preview** button.

## Titles

Each store picture has its title (`Words.titles` in `words.dart`) above the
app, in a frame. The app is drawn at the size it has in the frame, so it stays
sharp, and the picture keeps the store's exact size. The website's pictures
are the plain app. They and the banners are in English only. Spanish is one set
for both Spain and Mexico, and Portuguese is Brazilian.
