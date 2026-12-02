# Old docs

The former contents of `docs/`, kept together in one file.

<!-- From docs/decisions.md -->

## Product decisions

Decisions the user has made. Build to them and don't re-ask. Add new ones
with their date.

### 2026-11-30

- **AI connections:** the app hosts an MCP server on the local network. An
  assistant such as Claude Desktop can list scores, read setlists and propose
  setlists. Proposals wait in the app until the user approves them, and the
  app itself sends nothing to the cloud.
- **Sync:** merge per score. Every score and setlist gets a permanent id
  shared across devices. Edits to different items are all kept; when both
  devices changed the same item, the newer one wins. Deletes sync through
  Trash.
- **First run:** bundle 4–6 short public-domain scores instead of just the
  Minuet.
- **Support › Website / Latest news:** keep the "no website yet" placeholder
  until a site exists.

<!-- From docs/setup.md -->

## Machine setup (once per machine)

1. JDK 17+: `winget install Microsoft.OpenJDK.17`, then set the user
   `JAVA_HOME` to it.
2. FVM: unzip the release from github.com/btwld/fvm into
   `%LOCALAPPDATA%\Programs\fvm` and add that folder to PATH. Then run
   `fvm install` in this repo.
3. Android SDK: unzip the Android command-line tools to
   `C:\Android\Sdk\cmdline-tools\latest`, set the user `ANDROID_HOME=C:\Android\Sdk`,
   add `C:\Android\Sdk\platform-tools` to PATH, and run
   `.\tool\setup-android.ps1`. Keep the SDK out of `AppData`: the Claude
   desktop app's shells see a virtualized copy of it.
4. `fvm flutter config --android-sdk C:\Android\Sdk --jdk-dir <JDK path>`

<!-- From docs/handoff-reflow.md -->

## Handoff: Reflow as one long horizontal line

### Why

Reflow is meant to make music bigger than the printed page allows. Today it
doesn't. It cuts each page into its systems (lines of music) and stacks them
top to bottom, each scaled to the screen width. A system is already about as
wide as the page, so it only grows by the page's side margins (roughly
10–15%). On a tablet, Reflow looks like plain Scroll with the margins and gaps
removed.

The fix is to lay the systems **end to end in one long horizontal line**, like
a teleprompter running sideways, at a **zoom the player picks** (up to 3×).
The line's height is no longer bound by the screen width, so the music can
grow as large as the screen height allows. Nothing is cut inside a system, so
no bar-line detection is needed.

### What it should do

#### The strip

1. Each page's zones (the detected systems, as today) are drawn one after
   another, left to right, across all pages in reading order.
2. Every zone is drawn at the same scale, so the music stays the same size
   from line to line. Zones are centred vertically on one shared middle line.
   There is a small gap between zones and a slightly larger one between
   pages.
3. Music always runs left to right, even in right-to-left languages.
4. **Zoom** goes from 1× to 3×. At 1×, the music is the size it is on a page
   fitted to the width of the screen's *shorter* side, so a zoom means the
   same in both orientations. Pinching the strip changes the zoom as well.
5. When the tallest zone at the chosen zoom is taller than the space between
   the bars, the strip can be dragged up and down. Turns never change the
   vertical position.
6. The page number in the seek bar follows the zone under a point one third of
   the way across the screen.

#### The Reflow bar

In Reflow, the reader's top bar is replaced by a Reflow bar with four
controls:

| Control | What it does |
|---|---|
| **Edit** | Opens the zone editor on the page now showing. |
| **Zoom** | Opens a small popover with a 1×–3× slider and − / + buttons (steps of 0.25×). |
| **Page / Scroll** | Switches the navigation mode. |
| **Exit** | Leaves Reflow and goes back to the view the player was in before. |

The bar shows and hides like the normal top bar. In Scroll mode it also shows
while scrolling is paused.

#### Navigation

There are two modes, saved globally like the other display options.

- **Page:** a turn moves the strip by **half the screen width**, animated.
  Taps on the left and right edges, pedals, keys, metronome turns and
  auto-advance all turn this way. A centre tap toggles the bars, as it does
  in other views.
- **Scroll:** the strip moves continuously.
  - A tap on the right edge (or pedal / key "next") speeds it up by one step.
    A tap on the left edge (or "previous") slows it down by one step.
  - A tap in the centre, or a key bound to auto-advance, pauses or
    resumes. (Space stays "next" by default, since pedals send it.)
  - The speed is shown briefly as a small label, for example "Speed 4", and
    saved for next time.
  - Scrolling stops at the end of the score. In a setlist, it continues to
    the next piece when "Continue to next setlist piece" is on.
  - The auto-advance transport is the same play/pause, so a pedal or key
    bound to auto-advance still works.

Swipes and drags move the strip by hand in both modes. In Scroll mode,
scrolling then carries on from wherever the player let go.

#### The zone editor

The editor opens full screen over the page now showing, in place of today's
small dialog.

1. Zones show as grey rectangles over the page.
2. Tap a zone once to select it and show its **resize handles** (corners and
   edges). Tap it again to show **Delete**.
3. A selected zone has a green handle at the middle of its top edge. Drag it
   down to **split** the zone into two: a line follows the finger, and
   releasing splits the zone at that height.
4. A control bar along the bottom holds:
   - **+** for a new zone, placed in the largest empty band of the page.
   - **‹ Page n ›** to move between pages.
   - **Reset**, which drops this page's zones and runs detection on it again.
   - **Done**.
5. Grips at both ends of the control bar let the player drag it up or down,
   out of the way.
6. After every edit, the page's zones are sorted into reading order (top,
   then left), saved with the score through `ScoreMarks.changed()`, and kept
   when the score is closed and reopened.

#### Out of scope for the first version

- Cutting systems at bar lines.
- Repeating the clef and key signature.
- Multi-column page layouts.
- Vertical Reflow.

### Where things are now

All paths are under `lib/features/reader/`.

| What | Where |
|---|---|
| System detection (white-space bands on a page rendered 300px wide) | marks/page_analysis.dart, `detectSystems` |
| Zones per page, the even-guess fallback, and detection | marks/score_marks.dart, `zones`, `zonesOf`, `detectZones` |
| Saving zones with the score | marks/score_marks_json.dart (`'zones'`) |
| Zone editor today (a dialog with Split and Remove, ‹ › between pages) | marks/reflow_zones_card.dart, opened as `ToolCard.zones` in reader_cards.dart |
| Drawing one zone cut out of its page | marks/pasted_music_layer.dart, `MusicClip` |
| The vertical Reflow strip | score_view/score_view_layouts.dart, `_Reflow._reflowView` |
| Choosing the strip, and taps | score_view/score_view_taps.dart (`_gestures`, `_onTapUp`) |
| Turns in scrolling views; Reflow currently passes no stops | score_view/score_view_scroll.dart, `_step` |
| Turn maths | score_view/page_turn_math.dart |
| Auto-advance ("moves a screen every `scrollSeconds`") | reader_autoscroll.dart |
| Scroll mode and half turns, which Reflow turns off | reader_display.dart (`_scrollMode`, `halfTurns`) |
| Starting detection and building the zone list | reader_body.dart (`_marks.detectZones`, `reflow: ...`) |
| Display options, one global set saved in prefs | reader_models.dart `DisplayOptions`, settings/prefs_json.dart |
| Display options card, with Reflow's Fit and Turn by rows | widgets/display_options_card.dart, widgets/display_rows.dart |

### Suggested design

#### 1. Data

- `DisplayOptions` gets these fields, saved in `prefs_json.dart` with
  defaults for old prefs:
  - `double reflowZoom = 1.5`, clamped to 1–3.
  - `bool reflowScroll = false` (Page mode).
  - `int reflowSpeed = 4`, an index into a fixed list of speeds in screen
    widths per minute.
- Zones stay as they are in `ScoreMarks`. For Reset, add
  `ScoreMarks.redetectPage(PdfDocument doc, int page)`, which leaves other
  pages alone.

#### 2. Layout maths (pure, unit-testable)

Put this in a new `score_view/reflow_layout.dart`:

```dart
/// Where each zone sits in the horizontal strip at [zoom], on a screen
/// whose shorter side is [shortSide]: x offsets, sizes, and the strip's
/// total width and band height.
ReflowLayout layoutReflow({
  required List<({int page, Rect rect})> zones,
  required double zoom,
  required double shortSide,
  double zoneGap = 24,
  double pageGap = 48,
});
```

The page width on screen is `zoom * shortSide`, and each zone's size is its
rect times that page size. Compute the layout again when the zoom, the screen
size or the zones change, not on every build. Add a way to find the zone at a
given x offset, for the seek bar.

Turn and speed maths go in `page_turn_math.dart`:

- `reflowTurnTarget(offset, viewport, max, dir)` returns the offset plus or
  minus half the viewport, clamped. It returns null at either end, so the turn
  goes past the end (to the next setlist piece) the way other views do.
- `reflowSpeeds` is the list of speeds, and `nextSpeed(index, dir)` moves
  along it, clamped.

#### 3. Drawing

- Put the strip in a new `score_view/reflow_strip.dart`. It is a horizontal
  `ListView` (or a `CustomScrollView` with `SliverList`) of `MusicClip`s.
  Wrap it in a vertical scroll when the band is taller than the screen.
  `score_view_layouts.dart` is already 266 lines, so remove `_reflowView` from
  it rather than growing it.
- Continuous scrolling reuses the auto-advance timer in
  `reader_autoscroll.dart`, which calls `ReflowStrip.scrollBy` every tick.
  The strip holds still while a finger is on it.
- `_step` in `score_view_scroll.dart` calls `reflowTurnTarget` in Page mode
  and `nextSpeed` in Scroll mode. `_onTapUp` sends a centre tap to pause or
  resume in Scroll mode.
- `reader_autoscroll.dart`: in Page mode, auto-advance turns half a screen
  every `scrollSeconds`. In Scroll mode, play and pause drive the ticker.
- Pinch to zoom on the strip writes `reflowZoom`. Keep the zone under the
  pinch's focal point steady while zooming.

#### 4. Reflow bar and Display options card

- Put the Reflow bar in a new `widgets/reflow_bar.dart`. Use Tabler icons:
  `pencil` for Edit, `zoom_in` for Zoom, `file`/`player_play` for the mode
  toggle, and `x` for Exit.
- Exit needs the view the player was in before Reflow. Keep it in
  `DisplayOptions` (for example `ViewMode reflowFrom`) so it survives a
  restart.
- Card: every row stays shown and keeps a fixed height. This is tested in
  test/features/reader/widgets/display_options_card_test.dart ("every view
  keeps the card the same height"); keep that test passing.
  - In Reflow, the **Fit** row becomes **ZOOM**, with segments
    **1× / 1.5× / 2× / 3×**. A zoom between them (from the slider or a pinch)
    lights no segment (`selected: -1`).
  - The **Turn by** row shows **Page / Scroll** segments. Its note at the
    right reads "Half a screen" or "Continuous".
  - Move "Edit zones…" to the Reflow bar. The card no longer needs it.
- Strings: add every new string to all 25 ARB files under `lib/l10n/`, with an
  `@` description in `app_en.arb`. Remove strings that are no longer used:
  `displayFitReflow`, `displayTurnReflow` and `reflowEditZonesBody` (if the
  new editor drops the explanation).

#### 5. Zone editor

Replace `marks/reflow_zones_card.dart` with a full-screen editor. Split it to
stay under about 300 lines a file:

- `marks/zone_editor.dart`: the screen, the page and the selection state.
- `marks/zone_box.dart`: one zone, with its resize handles, its split handle
  and the split line while dragging.
- `marks/zone_editor_bar.dart`: the movable bottom control bar.

Keep the edit operations (split at a y, resize, add, delete, sort) as pure
functions on `List<Rect>`, so they can be tested without widgets. Clamp zones
inside the page, and give them a minimum size (for example 2% of the page).

### Testing

- **Layout:** `layoutReflow` places zones end to end with the right gaps.
  Changing the zoom scales every width. The same zoom gives the same music
  size in portrait and landscape. The zone at a given x is found.
- **Turns:** `reflowTurnTarget` moves half a screen and returns null at both
  ends. `nextSpeed` clamps at both ends.
- **Zone edits:** split at a y, resize clamps to the page, add finds an empty
  band, delete, and sorting into reading order.
- **Prefs:** the new `DisplayOptions` fields round-trip through
  `prefs_json.dart`, and old prefs get the defaults.
- **Card:** Reflow shows Zoom and Page / Scroll segments, and the card height
  doesn't change across views.
- **Widget test:** in Scroll mode, a centre tap pauses and a right-edge tap
  speeds up.

### Done when

- At 2×, in both orientations, the music in Reflow is
  visibly twice the size it is on a page fitted to the screen's shorter side.
  It runs in one horizontal line across all pages.
- Page mode moves half a screen per turn by touch, pedal, key and
  auto-advance.
- Scroll mode scrolls continuously: the right edge speeds it up, the left
  edge slows it down, and the centre pauses.
- The Reflow bar's Edit, Zoom, Page / Scroll and Exit all work. Exit returns
  to the previous view.
- Zones can be split, resized, added, deleted and reset in the editor, and
  the fixes survive closing and reopening the score.
- A score with no detected systems still reads, using the even-guess zones.
- `fvm flutter analyze` is clean and `fvm flutter test` passes.

### Project rules that apply

These are from `AGENTS.md`; read it first.

- Run Flutter through FVM: `fvm flutter ...`.
- Keep files under about 300 lines.
- Use Tabler icons only (`TablerIcons`, drawn with `AppIcon`).
- Every layout must work in tablet portrait, tablet landscape and resizable
  desktop windows. Page turns must work by touch, pedal and keyboard.
- Tests mirror `lib/` under `test/`.
