# Setlist reader implementation plan

The reader changes and automated fixtures are in place. Device validation
is partial. See the verification notes below for remaining checks.
The reference is a single PDF containing the playable pages in running order.
Compare the visible pages after each input, including which side each page
occupies, the active entry, the scroll offset and playback state.

## Phase 0 — Record the baseline (13)

Follow [Reader performance checks](reader-performance.md) before changing
the reader. Extend the bundled-score workload with identical pages split
across PDFs. Record cold and warm results separately for within-piece and
cross-piece turns. Compare input-to-visible-page latency, p95 frame time,
frames over the display interval, rebuild counts and memory after repeated
passes. Keep device, refresh rate, orientation and build mode constant.

### Initial standalone baseline

On 2026-12-15, build be4a99b in profile mode on the TB361FU (Android 16,
1600 × 2560 portrait) completed 40 of 40 programmatic turns on the bundled
four-page score. Process RSS was 469 MiB before and 456 MiB after the turns.
Each batch measured the slower of build and raster time per frame.

| Batch | p95 | Frames over display interval |
| --- | ---: | ---: |
| Includes startup | 16.68 ms | 8/120 |
| Second | 3.87 ms | 0/120 |
| Third | 2.43 ms | 0/120 |

This single run did not measure setlist boundaries, physical inputs or long-term
memory use. Refresh rate and device temperature were not recorded during the run.

## Phase 1 — One page sequence (1, 6)

- **1. Spreads.** Resolve absolute positions to entry slot and local page.
  Preserve repeated entries. Skip failed PDFs and distinguish pending loads
  from failures. Share the resolver across previews, actual turns and
  backward navigation. Explicit piece selection places page one on the left
  and anchors subsequent turns there. Preserve alignment when reversing.
- **6. Navigation.** Beginning and end target the whole sequence. Add
  assignable piece start, piece end, next and previous actions. Previous
  always opens the preceding piece at page one. Cover pedals, keyboard,
  gestures and buttons. Preserve standalone behaviour.

Gate on the 3+1+3+1+2 fixture matching a ten-page PDF in both directions
for spread, single and alternate advances. Select the second entry directly
and verify B1/C1. Check half turns, custom splits, Continuous and Reflow.

## Phase 2 — Shared input and playback (2, 4, 5)

- **2. Timing.** Use the manual turn resolver. Reset the full countdown
  after a manual turn lands. Exclude loading delays. Preserve speed and
  transport across entries. Respect continuation settings and stop at the end.
- **4. Audio lock.** Constrain manual turns, timers, scrolling and shared
  spreads to the playing piece. Explicit cross-piece selection from the
  dropdown, seek bar or grid stops audio and opens the target. Unlock in place.
- **5. Rapid input.** Track the intended destination separately from animation.
  Apply each input in order, clamp at each edge and reverse immediately.
  Accelerate or omit intermediate animations when behind.

Compare timed and pedal sequences. Test five rapid presses, mixed directions,
inputs during loading and unlocking without a position jump.

## Phase 3 — Loading and rendering (9, 8, 10, 3, 12)

1. **9. Geometry.** Reuse persisted intrinsic dimensions. Cache screen layouts
   in memory by document revision, crop, mode and viewport. Invalidate affected
   geometry on edits or resizing while preserving reading position.
2. **8. Documents.** Start with current, three ahead and two behind. Adapt
   to resources and memory pressure. Pin visible and in-use documents.
   Keep counts, previews and search available after eviction.
3. **10. Scheduling.** Deduplicate work. Prioritise visible pages, active
   destinations, upcoming music, nearby previous pages, metadata and indexing.
   Reprioritise on jumps, ignore stale results and use idle time for extra work.
4. **3. Swiping.** Keep normal thresholds while loading. Complete the swipe
   immediately with a cached preview or a sized placeholder and subtle loading
   indicator. Replace it in place. Reserve edge resistance for genuine ends.
5. **12. Rendering.** Start with two screens ahead and one behind at display
   resolution. Adapt to direction, speed, rendering cost and memory. Include
   complete spreads and partial pages across boundaries.

Test a cold open, slow loads, missing files, direction reversal, a jump from
entry 3 to 40 and repeated passes through a large setlist. Verify stable
geometry, no stale pages and bounded memory after warmup.

## Phase 4 — Piece activation and search (11, 7)

- **11. Activation.** Prepare annotations and practice data ahead. Apply
  performance-critical actions once per activated entry, including MIDI.
  Preserve playback and metronome timing. Defer history, statistics and
  cleanup while retaining the correct entry and elapsed time.
- **7. Search.** Default to Entire setlist with Current piece available.
  Search the current PDF first and show progressive results in running order.
  Cache text per document and map matches to every occurrence. Preserve
  highlights and query through turns. Cancel stale work on close or scope change.

Check rapid jumps with repeated entries, forward and reverse result traversal,
unavailable PDFs, annotation ownership and audio-locked explicit navigation.

## Phase 5 — Measure and release (13)

Repeat phase 0. Isolate expensive rebuilds demonstrated by profiling,
especially during countdowns, background loads and overlay changes. Compare
again after each change. Report any regressions or untested hardware.

Run automated comparisons and physical tablet checks in portrait and landscape,
plus resizable desktop checks. Exercise touch, keyboard and a physical pedal
where available. Keep new strings in app localization. Update affected guide
sections and website copy with each feature, regenerate the guide, run focused
tests and use the queued project analyzer before committing.

## Verification notes — 2026-12-15

The reader and setlist-opening suite passed 785 tests. The tablet then
revealed that single-page advance skipped the last page of a previous
piece on reverse turns. Routing these turns through the shared resolver
fixed the skip. All 16 focused tests passed after the change. Project
analysis and the final analysis of the changed files were clean.

On the TB361FU in debug mode, all 40 programmatic forward and reverse
steps on the 3+1+3+1+2 fixture matched the reference positions across
whole spreads, single-page advance and alternate sides. The repeated-PDF
stall did not recur. This checks page positions in portrait, not frame
timing or physical input.

On the same tablet in portrait, the extended profile workload completed
40 standalone turns and 40 of 40 crossings. The three warm standalone
batches had no frames over budget in 360 frames. Crossings had 19 in
480 frames, with batch p95 frame times of 7.46, 11.21, 5.68 and 11.38 ms.
The p95 time to land was 149 ms including animation. Process RSS was
506 MiB after standalone turns and 495 MiB after crossings. These samples
do not establish long-run memory stability or a performance improvement.

The subsequent spread workload exposed a stall when reopening a repeated
PDF after eviction. Each occurrence now owns its listener and recovery is
bounded.

### High-priority follow-up

On the TB361FU in portrait, the post-fix profile baseline had 1 over-budget
frame in 480 crossing frames. A second run after keeping recently opened
neighbours during reversals had 13 in 480. CPU samples during the separate
file workload showed repeated toolbar text measurement and neighbour
preparation. The toolbar now reuses its label measurements, single-page
view watches only immediate playable neighbours, and distant opens no
longer refresh the seek controls when the available length is unchanged.

The final 90 Hz run completed 40/40 crossings, with p95 landing time
149 ms including animation and 8 over-budget frames in the comparable
480-frame batches. Including the final partial batch, 10 of 595 frames
exceeded 11.11 ms on the UI thread and none exceeded it during raster.
Warm standalone turns had 0 in 360. The variation between runs precludes
a speedup claim. The crossing rate of 1.68% remains above the 1% goal.

Both 60-file stress runs passed all 24 checks. Each run included six
Flutter pointer swipes, four Android-injected touchscreen swipes, eight
rapid turns with reversals, timed and half-page turns, continuous glide,
opening entry 40 from entry 3, and 236 next/previous piece transitions.
In the final run the first uncached reader open was observed at 81 ms
and entry 40 at 60 ms. The files were separate copies of the same
four-page asset. OS file caches may still have been warm.

The p95 observed time to activate each entry in successive passes was
30, 28, 28 and 27 ms. Process RSS after each pass was 779, 783, 788 and
789 MiB. The mixed workload had 264 over-budget frames in 6,000 sampled
frames, compared with 340 in 6,000 in the earlier run. These samples
include setup and deliberate rapid jumps. Track the UI cost of piece
activation and annotation loading separately on representative scores.

An Android-injected F8 reached the test app but did not start playback.
The shortcut callback worked in the harness. Check routing with a real
keyboard and pedal. Starting with the on-screen Play button at one second
per page advanced unattended from 1/240 through all 60 entries and stopped
at 240/240. Android sampled process RSS every 30 seconds for 4.5 minutes.
RSS was 958 MiB initially, peaked at 984 MiB and ended at 952 MiB.
During the follow-up interval 319 of 9,600 sampled frames exceeded budget.
This includes interaction with the controls. The run showed no sustained
memory growth over that interval.

All 786 reader and setlist-opening tests passed. Analysis of the six
changed Dart files was clean. The reversal test also verifies that memory
pressure releases spare documents. Physical finger and pedal input,
landscape, desktop resizing and long sessions with large scanned PDFs
remain open.
