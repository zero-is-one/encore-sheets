# Reader performance checks

Use the pinned SDK and a physical tablet in profile mode. The profile harness uses synthetic records, a bundled score, and an in-memory database. On the primary checkout, the extra Android project argument gives it a separate app identity. Linked worktrees already supply their own identity.

```powershell
fvm flutter devices
& .\tool\dev.ps1 run --profile -t tool/reader_profile.dart --android-project-arg=worktree=profile -d <device>
```

Keep the tablet awake and the app in the foreground. Capture the lines containing `EncoreProfile`. Record model, refresh rate, build, orientation, and whether the device was warm. Repeat runs under the same conditions. Timings from the first frame batch include startup work.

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
