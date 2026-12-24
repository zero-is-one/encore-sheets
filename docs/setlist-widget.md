# The home screen widget, Today's setlist

Shows the setlist opened last, with its first pieces, on Android and iPad.
The iPad part was written on Windows: the TestFlight builds compile it, but
it has never been tested on a device. It is off until the steps below are
done, and a build without it is signed as before. Android needs no setup.

## Turn the iPad widget on

1. In the Apple Developer account, open Identifiers. Add the app group
   `group.com.encoresheets.encoreSheets` unless the share extension
   (share-extension.md) already has it, and enable **App Groups** with it on
   the app id `com.encoresheets.encoreSheets`. Add another app id,
   `com.encoresheets.encoreSheets.SetlistWidget`, with the same group.
2. Build with `ENCORE_WIDGET=true`. `tool/dev.sh` reads it from the repo's
   GitHub Actions variables, like the other `ENCORE_*` ids, and writes the
   xcconfig files that sign the widget, put it in the app, and switch the
   app's entitlements.
3. Choose the signing team in Xcode for both Runner and SetlistWidget if it
   asks.

## How it works

- A widget runs without Flutter. `lib/features/home_widget/` writes a small
  JSON summary (text in the app's language, and an `encore://` link for each
  part) whenever the setlist or the language changes, and the native side
  keeps it and redraws the widget.
- Android: `SetlistWidget.kt`, `SetlistSummary.kt`, `res/layout/setlist_widget*`
  and `res/values*/widget_*`. iPad: `ios/SetlistWidget/` and
  `ios/Runner/SetlistWidgetUpdates.swift`.
- Taps go through `lib/features/links/`. `encore://setlist/<uid>` takes
  `?piece=<score uid>&slot=<n>`, and `encore://setlists` shows the list.
- The widget only opens the reader, so what Restrictions lock stays locked.
- The widget picker's name and description, and the text before the app has
  run, are native. `fvm dart tool/l10n/build_widget_strings.dart` writes them
  from the ARB files; run it after translating.

## Test

1. Put the widget on the home screen before opening a setlist, then tap it:
   the Setlists list opens.
2. Open a setlist: the widget shows it. Rename, reorder and delete it.
3. Tap a piece, and the title, with the app closed, in the background on
   another score, and already on that piece (its page stays).
4. Both sizes, upright and sideways, dark and light, with large text and a
   long setlist name.
5. Android: start from the widget, go to another score, and reopen the app
   after the system has closed it: it stays on that score.
6. Android: a worktree build's widget opens that build.
7. iPad: tap a piece while a score window is open beside the main one, and
   while only a score window is open.
8. iPad: a build without `ENCORE_WIDGET` still builds and signs, and holds no
   `PlugIns/SetlistWidget.appex`.
