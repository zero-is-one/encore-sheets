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
   page by page instead. See "Every part settled on its own".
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
   The engine waits for each answer. (Taken out 2026-12-24, with the other
   rules than "the newest wins" and "one side matches".)
7. **Records** of when each part last changed and what it replaced, kept by
   each library: see "Every part settled on its own". (Until 2026-12-24: a
   memory of what both sides had, per peer.)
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

## Every part settled on its own (2026-12-24)

Replaces "Markings are never replaced silently (2026-12-16)" and decision 9's
memory per peer. Sync kept having bugs for four reasons: whole blocks were
settled at once, a removal was guessed from something being absent, pages were
known by their number, and what both sides had last was remembered per pair of
devices. Now each library keeps, for every small thing in it, *when it was
last changed and which versions it replaced*, and carries that along to
whatever it syncs with. Nothing is remembered about the other side.

**Items.** A score, setlist, library or paper (a *holder*) is taken apart
into items (`engine/items/`): one per field, tag, category value, library it
is in, bookmark, link, button, crop, page of ink, track, folder, entry… Each
has a name (`f/title`, `t/study`, `ink/<page id>`) that is the same on every
device, and a value. Putting a holder's items together again gives the same
data. Arrangements (a setlist's entries, a library's categories, a score's
links) are items too, called `order` and the like.

**Records.** `Rec{fp, at, over}` per item, kept in the library's own database
(`sync_items`, one row per holder; it goes with backups):

- `fp`: fingerprint of the value; empty for a removed item (a *tombstone*);
- `at`: when it changed;
- `over`: up to 8 versions it replaced, by fingerprint, and the latest date
  of each. (Records from before 2026-12-25 have no dates there: the record's
  own `at` stands for them, as what it replaced was made before.)

They're brought up to date whenever the library is read for a sync (`dated`):
an item with another value than its record is dated by its section's edit
time, always later than its old record; a record whose item is gone becomes a
tombstone. A holder without records yet dates its items by their section and
has no tombstones: exactly what older versions knew.

Some removals are nobody's decision and leave no tombstone; the record is
dropped: being in a library that was deleted, a value its category doesn't
have any more, the entry of a score that was erased (unless the user took it
out of the setlist before: that's noted as the setlist is saved).

**Choosing.** Of two records of an item:

1. the same fingerprint: nothing to settle;
2. one lists the other in `over` (and not the other way around): it was
   made knowing the other, so it wins whatever the clocks say. The same
   value made after the date listed is another version, that somebody went
   back to (unless that one lists nothing itself: then its date may just be
   that of its section, and the fingerprint is enough);
3. otherwise both changed: the later date wins; at the same date a value
   beats a removal, then the larger fingerprint.

The winner takes the other's fingerprint into `over`. The result is the same
whichever two devices sync first. Whether a holder is there at all is an item
too (`@`), but any item changed after the deletion keeps it.

A book that comes back brings the pieces deleted along with it: those with the
book's own date. So a piece deleted by itself keeps its date on its way to other
devices, and where another device deleted it with its book, sync says so
(`SidePlan.deleted`, no change the user sees).

**Pages.** A PDF's pages have ids: the start of the PDF's hash and the
index, so two devices with one PDF agree without talking. A page edit
(turning, moving, inserting, deleting) writes the ids along
(`pages/<score>`), so a page keeps its id for good and what's on it follows
it. Items name pages by id. A piece's pages are its book's ids; its `range`
is the list of them. When both sides have other pages (both replaced the PDF
and neither knows the other's), they're matched by number, once.

A page deleted on one side is back when the other side's PDF is taken, which
has it. So are the marks on it and the pieces made from it, as that side has
them: that they went with the page is no removal of theirs. A bookmark or
piece over several pages that has just those left of them gets the others
back; one whose pages were chosen anew meanwhile stays as it is.

What's on a page the resulting PDF doesn't have: marks go with the page; ink
that somebody drew without knowing goes on a hidden layer at the nearest
page. A piece none of whose pages are left goes to the Trash.

**Ink** is one item per page. If both sides changed a page, the chosen
version shows and the other goes on one hidden layer per score and sync,
"From Anna's iPad, Dec 16", named by its content so a retry or a third device
adds nothing. No layer if the version that shows has all its marks.

**Recordings** put on a score on two devices: the later is the one that's
synced. A device that gets it while it has another, which the other device
didn't know of, keeps its own on the score too. A folder only carries the one,
so that's for the device that syncs after the other.

**After choosing**, each side's result must make sense there: a value only
where its category lists it, a library only if it isn't deleted, page turns
only with the recording they were made for, a file only if somebody has it.
What a side leaves out of a sync (annotations off, audio off, delete off, "leave
it out") keeps that side's own items, put on the pages the score ends up
with.

**Directions.** Both ways: as above. "Make this device match": the source's
items win, dated past both; what the source doesn't have is removed if
deleting is on. A backup: as above, but only this device changes and no
score, setlist or library is deleted.

**Records after a sync.** Each side gets the merged records with its changes.
What it then has is read again: an item as planned takes the merged record,
one that's as before keeps its own, anything else is dated now. A sync that
fails leaves the records of what did land.

**Older versions of the app.** The folder format goes from 4 to 5 and the
device protocol from 5 to 6: an older app says it must be updated, rather
than dropping the records. A folder last written by an older app is read
without records, dated by section. The first sync after the update knows
nothing of removals inside a score made just before it: such a tag or
bookmark can come back once. Deleted scores, setlists and libraries don't,
as those were always dated.

**Setlists and deleted scores.** The place of a deleted score stays in the
setlist in the folder, and on devices that still have it in the Trash, so it's
back where it was when the score is recovered.

**Coming back.** Something that comes back after it was deleted (recovered, or
changed later elsewhere) passes that on as a change of its own, once, to sides
that never lost it: another device may still bring them the deletion.

**The random test** (`test/features/sync/random`) checks all this: devices
that do random things and sync now and then end up with the same, nothing lost
and nothing back. After changing anything here, run it with a few hundred
seeds (`SYNC_RUNS=300`).

Page zooms aren't compared: each device keeps its own.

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
9. Records of every part in each library, no memory per peer (since
   2026-12-24).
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
