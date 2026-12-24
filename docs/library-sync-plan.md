# Library sync: implementation plan

Builds the library sync spec (device, cloud folder, backup file) by extending
the existing engine in `lib/features/sync/`, following the decisions made on
2026-12-06 (listed at the end). Each stage is one mergeable change: analyzed
clean, with its tests, files under ~500 lines.

Sync stays manual and stays in the Sync card in Tools. New strings go in
English only until stage 12.

---

## Stage overview

| # | Stage | Depends on | Can run alongside |
|---|---|---|---|
| 0 | Clean-up | – | 1 |
| 1 | Sections and edit times | – | 0 |
| 2 | Merge engine (pure Dart) | 1 | – |
| 3 | Applying plans, new data kinds, files | 2 | – |
| 4 | Sync screen | 2 | 3 |
| 5 | Backup and snapshot source | 3, 4 | 6, 8 |
| 6 | Device sync over Wi-Fi | 3, 4 | 5, 8 |
| 7 | Bluetooth (Android) | 6 | 8–11 |
| 8 | Cloud folder sync: core and WebDAV | 3, 4 | 5, 6 |
| 9 | Dropbox | 8 | 7, 10, 11 |
| 10 | OneDrive | 8 | 7, 9, 11 |
| 11 | Google Drive | 8 | 7, 9, 10 |
| 12 | Translations and help text | all | – |

Stages 9–11 need things only you can do first: app registrations and
client ids (see "Needs from you").

---

## Stage 0: Clean-up

- Remove `SyncMethod.iCloud`, `ICloudDetails` and their strings.
- Remove the old folder formats: `legacy_remote.dart`, the zip migration and
  `SyncReportNote.legacy*`. Old folders are now "not an Encore sync folder".
- **Fix:** setlists drop entries whose score is missing
  (`setlistFromSync`). Interim fix: turn them into empty slots labelled with
  the title. Stage 1 makes the slots refill themselves.

Tests: update `legacy_remote_test`, `sync_card_test`; add a setlist case.

## Stage 1: Sections and edit times

Give every score sections that are compared and dated separately, each
stamped **when saved**, not at sync time.

| Section | Contents today | Stored in |
|---|---|---|
| `details` | Score fields except local-only ones (id, file, openedAt, annotated, uid, times); marks: bookmarks, links, buttons with their MIDI, crops, angles, splits, zones, cuts, zooms; metronome and tuner settings | `library.json`, `marks/<id>`, `practice/<id>` |
| `groups` | The score's library memberships (`Score.libraries`) | `library.json` |
| `display` | Per-score display overrides (`ScoreDisplays`) | `prefs.json` |
| `midi` | `ScoreMidi`: open messages, trigger, output | `midi.json` |
| `annotations` | Ink layers and items (incl. pasted music), stamp references | `ink/<id>` |
| `audio` | Linked track: file, name, length, speed, pitch, keep-playing, cues | `practice/<id>`, `audio/<id>/` |

- Add `Score.edited`: section → time, saved in `library.json`. An entry
  that's missing falls back to `updatedAt`, then `addedAt`.
- One stamping point, `Library.stamped(int id, ScoreSection s)`, called
  from every save path: library field edits, `ScoreMarks` save,
  `InkModel` save, `PracticeStore.save` (stamping only the parts that
  changed: details or audio), `MidiHub` per-score edits, `ScoreDisplays`
  edits. Stamping must not trigger a full library save per ink stroke:
  batch it through the existing delayed save.
- `SetlistPlaceholder` gets an optional `uid` (the missing score's).
  When a score with that uid arrives, the slot is filled with it.
- Remove `untrackedEdits` and the content check in `prepareLocal` that
  stamped edits at sync time.

Tests: each save path stamps only its own section; old files load with
fallback times; a slot refills when its score arrives.

## Stage 2: Merge engine (pure Dart, no I/O)

Replaces `mergeLibraries`. Lives in `lib/features/sync/engine/`.

1. **`SyncOptions`** plus **`SyncOptionRules`**. Fields: direction
   (pushOther / pullThis / twoWay), addNew, delete, details, annotations,
   midi, groups, notes, display, audio (ignore / noTransfer / transfer),
   merge behaviour (newest / ask / onlyNew / onlyNewAsk / alwaysThis /
   alwaysOther), keepScreenOn, onlyDifferences, and for cloud only
   checkChanged and searchNew. The rules decide what's shown, what's forced
   off and what flips when the direction changes, and work the same in
   every mode. "Delete" now also shows for two-way (decision 20). Stored
   per mode: `sync_device`, `sync_cloud`, `sync_backup`.
2. **Snapshot model**: what each side sends. For each score: uid, local id,
   pdf hash and size, parent (for items), and for each section a content
   key, edit time and data. Also setlists, libraries and deletion records.
   Replaces `SyncManifest`/`SyncItem`.
3. **Matching**: by uid first. For scores still unmatched, by PDF hash.
   Several candidates → the `ask` callback ("Which score is this?"). Matches
   are remembered for the whole run.
4. **Winner**: the merge behaviour, then the direction gate (a one-way sync
   never writes to the protected side). In "newest", the side that changed
   since the last sync wins, whatever the clocks say; the dates decide only
   when both changed or nothing is remembered. Equal times fall back to the
   content key, so both sides agree. Two-way "newest" merges annotations
   page by page instead. See "Markings are never replaced silently".
5. **Plan builder**: produces operations for each side:
   - add, update section, trash, restore, put/delete setlist, put/delete
     library, plus file transfers
   - two-way follows deletions; an edit made after the deletion wins and
     restores the item
   - adding an item adds its parent; a parent still used by items is
     never trashed (log it)
   - setlist entries without a score on the target become slots carrying
     the uid
   - "only add new" skips everything both sides have
6. **Ask**: an async `MergeAsker` interface with "apply to all remaining".
   The engine waits for each answer.
7. **Per-peer memory**: what both sides had after their last sync, keyed by
   peer (device id, or service + folder path). Two-way runs update it;
   one-way runs update only what was written; backups keep none. See
   "Markings are never replaced silently".
8. **Clock check**: takes the measured offset; over 2 minutes, raises a
   warning that the caller shows, if the dates decide anything in this run.

Tests (most of the coverage): the option rules; every merge behaviour ×
every direction; matching; items and parents; slots; deletion timing;
one-way protection; apply to all.

## Stage 3: Applying plans, new data kinds, files

- **Applier**: files go to a staging folder `sync-incoming/<peer>/`, named by
  hash and checked as they arrive. Nothing changes until every file needed
  is there; then: snapshot, apply all operations, flush, clear staging.
  An interrupted run leaves staged files behind, and the retry reuses
  them.
- Readers and writers for every section: details (library fields, marks,
  practice metronome/tuner), display (`ScoreDisplays`), midi (`MidiHub`;
  an output not present here → all devices), annotations (`ink/<id>`), audio
  (`practice/<id>` track part plus the file).
- **Custom stamps**: collect the stamp ids used by the synced annotations;
  send and merge only those into the stamp collection (match by id).
- **Fingerprints**: generalise `SyncState.pdfOf` to any file (PDF, audio,
  stamp image). Keep SHA-1 (already a dependency); the spec's xxHash isn't
  needed. Cached by size and time.
- Deletions go to the Trash (`trashSyncedScore`, `trashSyncedSetlist`), never permanently.
- **`SyncRun`**: logs (timestamped lines with an "only differences" filter;
  long-press copies), progress (holds at 99% until done), cancellation.

Tests: apply/rollback with a temp `AppStorage`; staging reuse; stamps in
use; audio-file modes.

## Stage 4: Sync screen

The Tools Sync card grows into three modes: **Device**, **Cloud folder**,
**Backup or snapshot**.

- Options panel driven by `SyncOptionRules`. On short screens a Settings
  button opens the same controls in a dialog.
- Progress bar, status log, "Show only differences", Start/Cancel. While
  running: controls disabled, screen kept on (wakelock), close asks to
  confirm cancelling.
- Dialogs: merge (two columns of the values that differ; Use this side /
  Skip / Use other side; Apply to all; closing asks to cancel the sync),
  "Which score is this?", empty-library guard, clock warning, mass-deletion
  warning.
- Each mode's own screen parts are added in stages 5–8 (device list, folder
  chooser, file/snapshot picker).
- Layouts checked in tablet portrait, tablet landscape and narrow and wide
  desktop windows.

Tests: widget tests for the option rules in the UI, the merge dialog and
cancel confirmation.

## Stage 5: Backup and snapshot source

- **Streaming zip reader**: list the entries (name, offset, size) using
  `archive`'s file streams, and pull out one entry only when needed. A
  corrupt entry is skipped with a log line. Never write to the backup.
- Builds a snapshot (stage 2) from the backup's `library.json`, `marks/`,
  `ink/`, `practice/`, `midi.json`, `prefs.json` (display overrides) and
  custom stamps, matching files by the backup's own score ids.
- Direction is fixed to "update this device". Scores missing from a
  backup without PDFs are skipped and logged ("no PDF in backup").
- Source picker: a backup file (reject anything else clearly) or one of
  this device's snapshots ("Before sync · yesterday 14:02").

Tests: build a backup in a temp folder, sync from it; one without PDFs; a
corrupt entry; a non-backup file.

## Stage 6: Device sync over Wi-Fi

- **Transport**: a byte-stream interface (`SyncLink`) so Bluetooth can plug
  in later. Frames are `u32 type`, `u32 length`, payload. Files are streamed
  in 64 KB chunks after a header (id, size, hash) and checked at the end.
  Keep-alive every 10 s; give up after 60 s of silence. Connecting times out
  after 10 s.
- **Messages**: hello (protocol version, device id, name, clock), pair
  code and accept/refuse, options summary, snapshot request/reply, file
  request/data, apply-plan (host → joiner operations), waiting-for-host
  (with the current question), barrier, done/done-ack, cancel. A version
  mismatch stops with "update the app on both devices". The old JSON-lines
  protocol and `LanBeacon` are removed.
- **Host**: advertises over Bonjour/mDNS (service type e.g.
  `_encoresync._tcp`) with name, device id and protocol version; listens on
  TCP; runs the engine; shows merge dialogs; sends the joiner its
  operations and files.
- **Joiner**: lists nearby hosts, plus Connect by IP (pre-filled with the
  last address or this subnet). It sends its snapshot and files on request,
  applies the host's plan through the stage 3 applier, and shows "Waiting
  for <host> to decide: …" during questions.
- **Pairing**: once connected, both screens show the same 4-digit code;
  the host taps Accept.
- **Clock offset**: measured from the hello round trip.
- **Platforms**:
  - mDNS package: pick one with a permissive licence that supports
    Android, iOS, macOS and Windows (`bonsoir` is a candidate; check it)
  - iOS/macOS `Info.plist`: `NSLocalNetworkUsageDescription`,
    `NSBonjourServices`
  - macOS sandbox network client/server entitlements
  - Android multicast lock if the package needs it
  - Windows firewall prompt mentioned in the help text

Tests: framing and chunking against an in-memory link; a full host/joiner
run over loopback with two temp libraries; cancel and peer lost; staged
files reused on retry.

## Stage 7: Bluetooth (Android)

- First: evaluate classic-Bluetooth (RFCOMM) plugins. The plugin must be
  maintained, permissively licensed (no GPL/LGPL/AGPL; don't read their
  code otherwise), and support a server socket. If none qualifies, write
  a small Kotlin platform channel: `BluetoothServerSocket` with a fixed
  service UUID, discovery, a request to become visible, and streams that
  implement `SyncLink`.
- Permissions: `BLUETOOTH_CONNECT`, `BLUETOOTH_SCAN` and
  `BLUETOOTH_ADVERTISE` on Android 12+, location on older versions.
- UI: "Connect using: Wi-Fi / Bluetooth", shown on Android only. The host's
  switch reads "Visible to others", the joiner's "Searching…". Falls back
  to Wi-Fi if Bluetooth is off or unavailable.
- Longer keep-alive and timeouts for the slower link.

Tests: `SyncLink` contract tests; manual test on two Android devices.

## Stage 8: Cloud folder sync, core and WebDAV

- **`CloudDrive` interface** (extends the import one): list, stat (with
  etag/revision), download as a stream, conditional upload, delete, make
  folder, move/rename. WebDAV implements it with `If-Match` ETags.
- **Folder layout**:
  - `encore-sync.json`: format version, app version, last writer device
    and time
  - `library.json`: the snapshot, with file paths inside the folder, and
    the ids of its last writes (`writes`)
  - `index.json`: for each file its path, hash, size and etag/modified time
  - `scores/<Title> (<uid8>).pdf`, `audio/<Title> (<uid8>).<ext>` and
    `stamps/<id>.json`
  - a renamed score has its files renamed on the next sync
- **Run**: download the manifest, library and index; check the format
  version; empty-library guards; run the engine; transfer files; delete
  files nothing refers to and folders left empty; upload the index, then
  the library, **only if unchanged since read**, otherwise download
  again, merge again and retry (up to 3 times).
- **First use**: an empty folder asks "Upload this device's library?". A
  folder with other content that isn't a sync folder is refused.
- **"Check for changed files"**: a file whose etag/modified time differs
  from the index is streamed and re-hashed.
- **"Search for new files"** (two-way only): files the index doesn't know
  are downloaded and run through the normal import pipeline, then added
  to both sides.
- Folder choice: reuse `CloudBrowserDialog` and remember it, one folder
  per device (a sync covers every library); device folders are refused.
- Clock offset: the server's `Date` header or the modified time of a file
  just uploaded.
- Retries on network errors; clear messages for "out of space", "folder
  missing" and "can't create folder".

Tests: a fake `CloudDrive` in memory: first upload, a normal run, two devices
writing at once (conditional write fails → merge again), renames,
changed files, new files.

## Stages 9–11: Dropbox, OneDrive, Google Drive

For each service:
- OAuth with PKCE: mobile redirect through `app_links`, desktop through a
  loopback redirect. Tokens stored in `SecretStore`, refreshed
  automatically.
- A `CloudDrive` implementation:
  - **Dropbox**: path-based; conditional upload in "update" mode with the
    revision
  - **OneDrive**: Graph API, items addressed by id (cache of path ↔ id,
    missing folders created); `If-Match` with the eTag
  - **Google Drive**: `drive.file` scope; ids and parent folders; check
    the revision just before writing; **"Check for changed files" and
    "Search for new files" hidden**
- Mark the service `available`, which also turns it on in cloud import.

Tests: the same fake-driven tests as stage 8, run against each driver's
request/response code with recorded answers.

## Stage 12: Translations and help text

- Translate every new string into the other 24 locales in one pass.
- Help text: what each option does; two-way follows deletions; "Ask me"
  dialogs appear on the host; use a hotspot when there's no shared Wi-Fi;
  use an empty folder for cloud sync and don't edit it by hand except to
  replace files.
- Remove strings that are no longer used.

---

## Markings are never replaced silently (2026-12-16)

Annotations used to be settled as one part per score, by date: the losing
side's whole ink was replaced. Now:

**Who changed.** After a finished sync, both sides' fingerprints are
remembered per peer (`SyncMemory`, in `sync_memory.json`): each compared
part of each score, annotations page by page (and the score's own layers),
and each setlist, library and paper. Next time in "newest":

- one side differs from what's remembered: that side wins, whatever the
  dates say. What it writes over a later date is dated just after it, so
  app versions that go by dates agree;
- both differ: a real conflict. Annotations are merged; other parts go by
  date;
- some things are settled piece by piece (`Pieces`), each remembered on its
  own: a library's name, categories and values; a score's libraries, its
  fields and marks, its values in each category, its metronome and tuner; a
  setlist's place and the rest of it. Page zooms are never compared;
- nothing remembered: other parts go by date, and pages that differ count as
  changed on both sides;
- a score deleted on one side and unchanged on the other since is deleted,
  whatever the dates say.

Setlists are only remembered as a whole by syncs that include notes. The order of
setlist folders still goes by its own date.

**What's remembered is only what's true** (`remembered`, `rememberSync`). A
part is remembered if it was compared and is the same on both sides after
the run: the changed scores are read again here, and a joining device says
what it has after applying. Anything else (left out, skipped, not compared,
failed) keeps its older fingerprint, which is still what both came from. A
run that fails remembers nothing. Scores that are gone are dropped. Being up
to date counts as a sync.

**A record is ignored unless both sides still come from that sync**
(`PeerMemory`); the sync then goes as a first one, which loses nothing:

- *This library*: the record and the library's database (`sync_lineage`)
  carry the same random stamp. `sync_memory.json` is never backed up or
  restored, the stamp goes with the library, so a library restored from
  before the sync, or started over, doesn't match.
- *Another device*: both keep the record under the same mark, which the
  joining device sends with its library.
- *A cloud folder*: the mark is the id of the folder's last write.
  `library.json` lists the last 400 (`writes`), so changes by a third device
  still match, and a folder put back to an older state doesn't. Apps from
  before this drop the list when they write: nothing is remembered until a
  newer app has written again. The folder's format version is unchanged.

**Merging annotations** (`InkMerge`, two-way "newest" only):

- a page changed on one side is taken from it;
- of a page changed on both (clearing it counts), the newer version shows,
  and the other goes on one hidden layer per score and sync, "From Anna's
  iPad, Dec 16". No layer if the newer version has all its marks;
- layer lists changed on both are joined; text, stamps and shared layers go
  along with the marks;
- the layer's id is made from its content, and marks are compared whatever
  layer they're on, so merging again (a retry, a third device, a run that
  stopped halfway) adds nothing. New layers with such an id start hidden on
  every device; an app from before this shows them as ordinary layers;
- pages are matched by number. If the two sides have a different number of
  pages (or an item another page range), they don't line up: the marks of
  the side whose PDF is kept show as they are, and the other side's changed
  pages go on the hidden layer at the same page numbers (past the end: the
  last page). The replaced PDF goes to the Trash as an earlier version.

The preview, the log and the report say how many scores got such a layer.
Asking rules still ask about a score's annotations as a whole, and "always"
rules still mirror.

**Defaults**: device and cloud sync start as two-way, "newest". Saved options
stay as they are, also those that are the old default.

**Warnings** (`warningsFor`), each once per run, before anything changes:

- markings a mirroring sync would replace that its target got since the last
  sync (nothing remembered: that are newer than the source's);
- deleting more than 10 scores, or more than a quarter of that side's
  library (from 3 scores up), and whether they go to a Trash: a cloud folder
  has none;
- clocks that differ, only if a date decides something.

Device protocol 5: the joiner sends its mark, says what it has after
applying, and remembers the sync. Devices with protocol 4 are told to update.

---

## Needs from you

- **Dropbox**: create an app in the Dropbox developer console and send its
  app key; redirect URIs to be agreed in stage 9.
- **OneDrive**: register an app in Microsoft Entra (personal and work
  accounts) and send its client id.
- **Google Drive**: a Google Cloud project with the Drive API on, an OAuth
  consent screen with the `drive.file` scope, and client ids for Android,
  iOS/macOS and desktop.
- **Bluetooth testing**: two Android devices. Wi-Fi device sync: at least
  one iPad and one Android tablet, plus a desktop.

## Assumptions to confirm

- **"Sync notes"** covers setlist notes and slot notes; the app has no
  per-score notes field.
- **Pasted music** (in marks) is synced with annotations, not details.
- Fingerprints stay SHA-1 rather than the spec's xxHash/Murmur.

## Decisions this plan follows (2026-12-06)

1. In device sync the host decides and the joiner applies the operations
   it sends.
2. Match by uid, then by identical PDF content; no title matching, no
   folder mappings.
3. One PDF per score; the "text display settings" option is dropped.
   Adding an item brings its parent.
4. Composer, genre, key and tags are fields under details; "Sync
   groups" covers setlists and libraries.
5. Missing setlist scores become slots that refill later.
6. Annotations sync along with the custom stamps they use; audio covers
   the linked track only.
7. Each section has its own edit time, stamped at save.
8. "Sync MIDI commands" covers `ScoreMidi`, including the output (falling
   back to all devices).
9. Last-sync memory per peer (what both sides had, since 2026-12-16).
10. Classic Bluetooth on Android, built now.
11. Bonjour/mDNS host list plus Connect by IP; matching code and Accept.
12. New binary protocol, with no compatibility with the old one.
13. WebDAV, Dropbox, OneDrive, Google Drive (`drive.file`); iCloud removed.
14. Conditional uploads, with merge again and retry.
15. Files named `<Title> (<uid8>)`; old formats dropped.
16. Backups read as a stream; scores missing from backups without PDFs
    are skipped; snapshots usable as a source.
17. Interrupted runs change nothing; retries reuse staged files.
18. Clock offset over ~2 minutes → warning, if the dates decide anything.
19. "Ask me" dialogs on the host only.
20. Two-way follows deletions; sync deletions go to the Trash.
21. English first, translations batched; entry point stays in Tools.
