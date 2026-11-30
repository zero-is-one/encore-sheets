# Encore Sheets — Product Spec (draft)

A digital sheet music reader and library manager, designed tablet-first.

Status: **draft**. Items marked `DECIDE` are open and must be settled before the
code that depends on them is written.

## Platforms

| Platform        | Priority | Notes                                              |
| --------------- | -------- | -------------------------------------------------- |
| Android tablets | Primary  | Stylus, Bluetooth page-turn pedals                 |
| iPad            | Primary  | Apple Pencil; builds need a Mac with Xcode         |
| macOS           | Desktop  | Builds need a Mac with Xcode                       |
| Windows         | Desktop  | Builds need Visual Studio "Desktop C++" workload   |

Phones: `DECIDE` — not supported, or supported with a reduced layout?

Desktop implications: mouse/keyboard input (arrow keys / PageUp/PageDown for
page turns, keyboard shortcuts), resizable windows, drag-and-drop import from
the file system, and native file pickers.

## MVP scope

### Reader
- [ ] Open and render PDF scores smoothly (large scanned files included)
- [ ] Page turns: tap zones, swipe, Bluetooth pedal / keyboard keys
- [ ] Portrait single page; landscape two-page spread
- [ ] `DECIDE` Half-page turns in MVP?
- [ ] `DECIDE` Annotations (pen, highlighter, eraser) in MVP or v2?

### Library
- [ ] Import PDFs (file picker; drag-and-drop on desktop)
- [ ] Metadata: title, composer, instrument, key, tags
- [ ] Search and filter
- [ ] Collections / setlists with ordering
- [ ] `DECIDE` Camera scanning to PDF?

### Out of scope for MVP (revisit later)
- MusicXML / notation rendering
- Cloud sync and accounts — `DECIDE` local-only MVP?
- Audio playback, metronome, tuner

## Technical decisions

| Area             | Candidate                          | Status   |
| ---------------- | ---------------------------------- | -------- |
| PDF rendering    | `pdfrx` vs `syncfusion_flutter_pdfviewer` | `DECIDE` after spike |
| Local database   | Drift (SQLite)                     | proposed |
| State management | Riverpod                           | proposed |
| Routing          | go_router                          | proposed |
| Annotation model | Vector strokes stored separately from the PDF | proposed |

PDF files live on disk in the app's documents directory; the database holds
metadata and references only.

## First spike

Throwaway prototype: open a 50+ page scanned PDF on a real tablet **and** on
Windows/macOS, and measure page-turn latency and memory. Its result picks the
PDF package.
