# Handoff: Reflow that cuts at bar lines, with a size choice

## Why

Reflow is meant to make music bigger than the printed page allows. Today it
doesn't: it cuts each page into its systems (lines of music) and scales each
one to the screen width. A system is already about as wide as the page, so it
only grows by the page's side margins (roughly 10–15%). On a tablet, Reflow
looks like plain Scroll with the margins and gaps removed.

The fix is to cut each system into **pieces of a few bars, always at bar
lines**, and stack the pieces at a **size the player picks**, the way text
re-wraps when you make it bigger.

## What it should do

1. In the Display options card, the player picks **Reflow** and a **size**,
   for example 1.5×, 2× or 3× the size of the music on a page that fits the
   screen width.
2. Each system is cut at its bar lines into pieces as wide as the screen allows
   at that size. The pieces are stacked top to bottom in one scrolling strip,
   across all pages, in reading order.
3. A cut never falls inside a bar. A bar too wide for the screen at the chosen
   size becomes a piece of its own, scaled down to fit the width.
4. A turn (tap, pedal, key, metronome, auto-advance) moves to the **top of the
   next piece** that isn't fully visible, so turns land on whole lines. Today
   Reflow turns a screen at a time, which can cut a line in half at the bottom.
5. When the detected cuts are wrong, the player can fix them in the zone editor.
6. If no bar lines are found in a system, it isn't cut: it's shown whole at
   screen width, as today.

Out of scope for the first version: repeating the clef and key signature at
the start of each piece, horizontal scrolling, and multi-column page layouts.

## Where things are now

All paths are under `lib/features/reader/`.

| What | Where |
|---|---|
| System detection (white-space bands on a page rendered 300px wide) | `marks/page_analysis.dart`, `detectSystems` |
| Rendering a page to an ink/paper grid (`_Grey`, `_render`) | `marks/page_analysis.dart` |
| Zones per page, the even guess fallback, and detection | `marks/score_marks.dart`, `zones`, `zonesOf`, `detectZones` |
| Saving zones with the score | `marks/score_marks_json.dart` (`'zones'`) |
| Zone editor (Split and Remove, ‹ › between pages) | `marks/reflow_zones_card.dart` |
| Drawing one zone cut out of its page | `marks/pasted_music_layer.dart`, `MusicClip` |
| The Reflow strip | `score_view/score_view_layouts.dart`, `_Reflow._reflowView` |
| Turns in scrolling views; Reflow currently passes no stops | `score_view/score_view_scroll.dart`, `_step` |
| Turn maths (`scrollTurnTarget`) | `score_view/page_turn_math.dart` |
| Starting detection when Reflow is on | `reader_body.dart` (`_marks.detectZones`) |
| Building the zone list passed to the score view | `reader_body.dart` (`reflow: ...`) |
| Display options model, one global set saved in prefs | `reader_models.dart` `DisplayOptions`, `settings/prefs_json.dart` |
| Display options card; Reflow's Fit and Turn by rows | `widgets/display_options_card.dart`, `widgets/display_rows.dart` |

Display options are **global, not per score**: one `DisplayOptions.shared`
saved in prefs. Zones (and the new bar cuts) are part of the score, saved in
`ScoreMarks`.

## Suggested design

### 1. Bar-line detection (new, pure Dart, unit-testable)

Add `detectBarLines(...)` next to `detectSystems`. It works on one system zone,
rendered at a higher resolution than system detection uses (for example 1200px
for the page width), so thin bar lines survive.

1. **Find the staves.** Staff lines are rows with long horizontal ink runs (say
   over 50% of the zone width). Group them five at a time into staves, and keep
   each staff's top and bottom line.
2. **Find bar line candidates.** A bar line is a thin column (1–4px at that
   resolution) whose ink covers almost all of each staff's height, from the top
   line to the bottom line, for every staff in the system. Allow gaps between
   staves: in piano and choir scores bar lines often break between staves.
   Stems, ledger lines, note heads and text cover only part of a staff, so they
   don't qualify.
3. **Merge** adjacent candidate columns. Treat double bars, final bars and
   repeat signs as one cut each, placed at their right edge.
4. **Return the cuts** as x fractions of the zone width, sorted. The system's
   own left and right edges are not cuts.
5. Run detection off the UI thread (`compute`/isolate), like the rest of the
   analysis, and only for zones without saved cuts.

Expect false positives from beamed stems in dense music and from vertical text,
and misses in faint or skewed scans. Keep the thresholds in one place and test
them on real scans (see Testing).

### 2. Data

- In `ScoreMarks`, add a per-page, per-zone map of cuts, for example
  `Map<int, List<List<double>>> barCuts` (page, then zone index, then x
  fractions). Save and load it in `score_marks_json.dart`.
- When a zone is split or removed in the editor, keep `barCuts` in step with
  the new zone list.
- In `DisplayOptions`, add the size, for example `double reflowScale = 2`, with
  a few allowed values. Save it in `prefs_json.dart`, with a default for old
  prefs.

### 3. Packing pieces (pure function, unit-testable)

```dart
/// Pieces of one system at [scale]: runs of bars, each at most [maxWidth]
/// wide on screen. A bar wider than that is a piece of its own.
List<Rect> packBars({
  required Rect zone,          // page fractions
  required List<double> cuts,  // x fractions of the zone
  required double scale,       // size on screen of one page-width unit
  required double maxWidth,    // screen width minus padding
});
```

Use a greedy fill: add bars to the current piece until the next one would
overflow, then start a new piece. Recompute when the size, the screen width or
the cuts change, not on every build.

### 4. Drawing and turning

- `_reflowView` draws the packed pieces instead of whole zones. `MusicClip`
  already draws any `Rect` of a page, so each piece is a clip at the chosen
  scale. Left-align the pieces. A narrower last piece of a system doesn't need
  stretching.
- Give `_step` in `score_view_scroll.dart` stops at the top of every piece,
  using `scrollTurnTarget`, the same way Scroll stops at page tops. Auto-advance
  keeps scrolling continuously.
- The page number in the seek bar keeps following the piece about a third of
  the way down the screen, as it does now.

### 5. Display options card

Every row on the card is always shown and keeps a fixed height. That's tested
in `test/features/reader/widgets/display_options_card_test.dart` ("every view
keeps the card the same height"); keep that test passing.

- In Reflow, the **Fit** row currently shows a one-line info box, "Each line
  fills the width", with an "Edit zones…" link. Replace the info box with size
  segments (`DisplaySegments`), for example **1.5× / 2× / 3×**, and rename the
  row's heading for Reflow to **SIZE**. Move "Edit zones…" to the Turn by row's
  info box.
- Change the Turn by line from "Turns a screen at a time" to something like
  "Turns a line at a time".
- Every new or changed string goes in all 25 ARB files under `lib/l10n/`, with
  an `@` description in `app_en.arb`. Remove strings that are no longer used.

### 6. Zone editor

`marks/reflow_zones_card.dart` shows one page with its zones. Add:

- Bar cuts drawn as vertical lines inside each zone.
- Tap a cut to select it, with **Remove cut**.
- An **Add cut** mode: tap inside a zone to add a cut at that x.
- Keep the existing Split and Remove for zones.

Editing a cut saves through `ScoreMarks.changed()` like the other zone edits.

## Testing

- **Unit tests for detection** on synthetic ink grids: one staff with bar lines;
  a grand staff where the bar line breaks between staves; stems and beams that
  must *not* count; a system with no bar lines. Factor the grid logic so it
  doesn't need a PDF.
- **Unit tests for `packBars`:** greedy fill, a bar wider than the screen, no
  cuts, and different scales.
- **Turn test:** stops land on piece tops (pure maths via `scrollTurnTarget`).
- **Card test:** Reflow shows the size segments, and the card height doesn't
  change across views.
- **Real scans:** try the sample library scores and a few real-world PDFs (clean
  engraving, a phone scan, piano, choir) on the tablet, in both orientations.

## Done when

- At 2× on the test tablet, upright, Reflow music is visibly about twice the
  size it is on a page fitted to the width, and every line break falls on a bar
  line.
- Changing the size re-wraps the strip immediately, with no detection rerun.
- Turns land on the top of a line, never mid-line.
- A score with undetectable bar lines still reads, shown whole as today.
- Wrong cuts can be fixed in the zone editor, and the fixes survive closing and
  reopening the score.
- `fvm flutter analyze` is clean and `fvm flutter test` passes.

## Project rules that apply

These are from `CLAUDE.md`; read it first.

- Run Flutter through FVM: `fvm flutter ...`.
- Keep files under about 300 lines. `score_view_layouts.dart` is already 266 lines,
  so put the Reflow strip in its own file. Put detection in its own file under
  `marks/`.
- Use Tabler icons only (`TablerIcons`, drawn with `AppIcon`).
- Every layout must work in tablet portrait, tablet landscape and resizable
  desktop windows. Page turns must work by touch, pedal and keyboard.
- Show every UI change on the test tablet with `.\tool\tablet.ps1`, as
  described in `CLAUDE.md`.
- Tests mirror `lib/` under `test/`.
