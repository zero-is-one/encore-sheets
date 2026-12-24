# Reader performance checks

Use the pinned SDK and a physical tablet in profile mode. The profile harness uses synthetic records, a bundled score, and an in-memory database. On the primary checkout, the extra Android project argument gives it a separate app identity. Linked worktrees already supply their own identity.

```powershell
fvm flutter devices
& .\tool\dev.ps1 run --profile -t tool/reader_profile.dart --android-project-arg=worktree=profile -d <device>
```

Keep the tablet awake and the app in the foreground. Capture the lines containing `EncoreProfile`. Record model, refresh rate, build, orientation, and whether the device was warm. Repeat runs under the same conditions. Timings from the first frame batch include startup work.

Use portrait for the one-page workload. The harness follows it with 40
alternating steps across the first boundary of a synthetic 60-entry setlist.
It counts a crossing only if the piece revision changes and the expected
local page is shown. The landing time ends at the first completed Flutter
frame with that revision. It includes animation time and does not measure
when the physical display or PDF raster finishes.

## Setlist stress run

In a worktree run the following on an Android tablet in portrait.

```powershell
& .\tool\dev.ps1 run --profile --dart-define=SETLIST_STRESS=true -t tool/reader_profile.dart -d <device>
```

This repeats the standalone and boundary measurements, then switches to
60 separate temporary copies of the bundled PDF. It exercises touch events
through Flutter, rapid opposite turns, timed and half-page advances,
continuous scrolling, a distant open and four traversals using the reader's
next and previous piece actions. Check every `check=` result, the number of
landings per pass (59), and final `stressDone failures=[]`. The timings for
each pass sample the active entry and mounted view at 20 ms intervals.
They do not measure when the last pixel was painted. The first open is
cold for the reader's document cache. The OS may cache the files on write.

Optionally add `--dart-define=ANDROID_SWIPE=true` and send a left, right,
left and right touchscreen swipe in response to successive `androidSwipe=`
markers. The app waits up to 4.5 seconds per marker. Only send events when
the isolated profile app is in the foreground.

## Spread and auxiliary workloads

The spread workload uses five entries cut from the bundled PDF, including
two repeated entries. It checks the sequence 3 + 1 + 3 + 1 + 2 in both
directions. To isolate this workload, pass `--dart-define=SPREADS_ONLY=true`
to the same run command. Expected zero-based starting positions are
`2,4,6,8,6,4,2,0` for whole spreads and
`1,2,3,4,5,6,7,8,7,6,5,4,3,2,1,0` for single and alternate advances.
Check left and right placement independently of the start position.

| Workload | Measurement |
| --- | --- |
| 10,000 synthetic scores | Median and p95 of 100 opens followed by an ID lookup with indexes already built. Ordering the visible menu and rendering the PDF are separate work. |
| Reader | 40 alternating programmatic steps on the bundled score. Each 120-frame batch reports p95 of the slower build or raster stage and how many exceeded the display interval. This is a proxy for jank. |
| Search and save | One indexed metadata query and one open followed by a flush in SQLite memory. Disk latency is excluded. |
| 1,000 alternating strokes | Recording time and total time through offscreen rasterization at 1600 × 2200. |
| 500-page PDF | 30 cold page requests at alternating 1600 and 2400 pixel widths. All pages reuse a rasterized bundled page. Real scans can have different decoding costs. |

RSS includes fixture creation, native allocations, and the Flutter engine. Compare repeated samples after warmup to check for sustained growth. A single peak cannot establish a leak.

## Acceptance checks on the regular app

Use `tool/dev.ps1 run --profile -d <device> --android-project-arg=worktree=profile` for the production entry point with separate test data.

- Measure a cold launch through the first interactive reader frame. Aim for under one second on the reference tablet.
- Time cached score opens, next-piece transitions and search responses. Targets are 150 ms, 100 ms and 100 ms respectively.
- Turn pages rapidly by touch, keyboard and a paired pedal, both directions. Look for visible response within one frame on cached turns and zero blank pages. Check portrait, landscape and a resized desktop window.
- Scroll continuously for 30 minutes, alternate large PDFs and repeatedly zoom scanned pages. Compare memory after the cache fills and at the end. Check the frame timeline for fewer than 1% dropped frames at the active refresh rate (16.67 ms at 60 Hz, 8.33 ms at 120 Hz).
- Repeat turns during sync with a test account. Annotate while presenting to a second display. Check highlighter overlap, pressure, and ink alignment after rotation.
- Simulate memory pressure and verify a readable preview persists. The renderer retries at half and quarter width before offering a manual retry if no image exists.

## Not checked yet

The setlist reader was last measured on 2026-12-15, on a TB361FU at 90 Hz in
portrait. All 60-file stress checks passed, and crossings between pieces
landed in 149 ms (p95, animation included). Of the crossing frames, 1.68%
were over budget, above the 1% goal. Still open:

- Physical finger, keyboard and pedal input. An Android-injected F8 reached
  the test app but did not start playback, so check that shortcut on a real
  keyboard and pedal.
- Landscape, and resizing a desktop window.
- Long sessions with large scanned PDFs.
- The UI cost of activating a piece and loading its annotations, on
  representative scores.
