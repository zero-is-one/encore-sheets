import 'dart:async';
import 'dart:collection';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:math' as math;

import 'package:drift/drift.dart' as drift;
import 'package:flutter/foundation.dart' show mergeSort;
import 'package:material_ui/material_ui.dart';

import '../error_log.dart';
import '../models/item_uid.dart';
import '../models/music_library.dart';
import '../models/score.dart';
import '../models/score_category.dart';
import '../models/score_section.dart';
import '../models/setlist.dart';
import '../models/setlist_folders.dart';
import '../models/setlist_note.dart';
import '../models/setlist_rearrange.dart';
import '../sample_data/sample_library.dart' as sample;
import '../storage/app_storage.dart';
import '../storage/db/library_db.dart' as db;
import '../storage/db/search_db.dart' show SearchDb;
import '../storage/db/sort_keys.dart';
import '../storage/draft_folder.dart';
import '../storage/library_arrival.dart';
import '../storage/library_check.dart';
import '../storage/pending_files.dart';
import '../storage/replace_file.dart';
import '../storage/save_trouble.dart';
import '../theme/category_colors.dart';
import '../values/value_match.dart';
import '../values/value_merges.dart';
import '../values/value_vocab.dart';
import 'earlier_versions.dart';
import 'last_played.dart';
import 'pdf_sources.dart';

part 'library_changes.dart';
part 'library_adopt.dart';
part 'library_arriving.dart';
part 'library_categories.dart';
part 'library_erase.dart';
part 'library_folders.dart';
part 'library_index.dart';
part 'library_items.dart';
part 'library_stamps.dart';
part 'library_json.dart';
part 'library_libraries.dart';
part 'library_load.dart';
part 'library_rows.dart';
part 'library_store.dart';
part 'library_store_read.dart';
part 'library_setlists.dart';
part 'library_setlist_trash.dart';
part 'library_sync.dart';
part 'library_trash.dart';
part 'library_values.dart';

/// A score in the Trash, when it was deleted, and when sync brought that
/// here (null: deleted on this device).
typedef TrashedScore = ({Score score, DateTime deletedAt, DateTime? arrivedAt});

/// The library: every score and setlist, the Trash, which setlist is
/// being played and which score is open. Saved to `library.db` whenever
/// it changes (in memory only when storage isn't initialised, as in tests,
/// where it starts with the sample library).
///
/// Every score and setlist has a permanent `uid` shared across synced
/// devices, and an `updatedAt` the library bumps on each edit. Scores and
/// setlists erased from the Trash leave a tombstone (uid → when), so sync
/// can tell a deletion from an item the other device never had.
///
/// Scores and setlists can belong to libraries ([MusicLibrary], see
/// `library_libraries.dart`): the menus show only the current one's.
/// There is always at least one: "My library" to start with.
class Library extends ChangeNotifier {
  factory Library.fromJson(Map<String, Object?> j) => _libraryFromJson(j);

  /// Items made without a uid (the sample library) get one here.
  Library._({
    required List<Score> scores,
    required List<Setlist> setlists,
    List<TrashedScore> trash = const [],
    List<TrashedSetlist> setlistTrash = const [],
    List<MusicLibrary> libraries = const [],
    Map<String, DateTime> goneScores = const {},
    Map<String, DateTime> goneSetlists = const {},
    Map<String, DateTime> goneLibraries = const {},
    Map<String, DateTime> recoveredSetlists = const {},
    String current = '',
    Map<String, List<int>> recents = const {},
    this.activeSetlistId,
    this.activePosition = 1,
    String? lastSetlistId,
    int? lastPosition,
  }) : lastSetlistId = lastSetlistId ?? activeSetlistId,
       lastPosition = lastPosition ?? activePosition,
       _libraries = libraries.isEmpty
           ? const [MusicLibrary.starter]
           : [...libraries],
       _goneLibraries = {...goneLibraries},
       _current = libraries.any((l) => l.uid == current) ? current : '',
       _recents = {
         for (final e in recents.entries) e.key: [...e.value],
       },
       _ordered = [for (final s in scores) _withUid(s)],
       _setlists = [
         for (final l in setlists)
           l.uid.isEmpty ? l.copyWith(uid: newUid()) : l,
       ],
       _setlistTrash = [...setlistTrash],
       _trash = [
         for (final t in trash)
           (
             score: _withUid(t.score),
             deletedAt: t.deletedAt,
             arrivedAt: t.arrivedAt,
           ),
       ],
       _goneScores = {...goneScores},
       _goneSetlists = {...goneSetlists},
       _recoveredSetlists = {...recoveredSetlists};

  /// The sample library (16 scores, 4 setlists), all reading the bundled
  /// test score.
  factory Library.sample() => Library._(
    scores: [...sample.sampleScores],
    setlists: [...sample.sampleSetlists],
    trash: [
      for (final (i, s) in sample.sampleTrash.indexed)
        (
          score: s,
          deletedAt: DateTime.now().subtract(Duration(days: [3, 12][i])),
          arrivedAt: null,
        ),
    ],
    activeSetlistId: 'spring',
    activePosition: 2,
  );

  /// The library in use. Replacing it (a load, a restore) forgets what
  /// was found on disk for the old one.
  static Library get shared => _shared;
  static set shared(Library l) {
    _shared._replaced = true;
    _shared = l.._replaced = false;
    invalidateFiles();
    documentChanged?.call(null);
    replaced.value++;
  }

  static Library _shared = Library.sample();

  /// Whether this was [shared], and its files are closed or another
  /// library's by now: work begun on it must not write there any more.
  bool get isReplaced => _replaced;
  bool _replaced = false;

  /// Moves on each time [shared] is replaced, for what listens to the
  /// library for as long as the app runs.
  static final replaced = ValueNotifier<int>(0);

  /// Days a trashed score is kept before it's erased.
  static const keepDays = 30;

  /// Days a tombstone is kept: long enough for every device to sync.
  static const keepTombstoneDays = 365;

  /// [s] with a uid.
  static Score _withUid(Score s) =>
      s.uid.isEmpty ? s.copyWith(uid: newUid()) : s;

  List<Score> _ordered;
  List<Score> get _scores => _ordered = _ix.ordered(_ordered);
  set _scores(List<Score> next) {
    _ix.reset();
    _nextId = null;
    _ordered = next;
    _changes.reconcile = true;
  }

  _Changes _changes = _Changes();
  Score? _live(int id) => (_ix..scores(_ordered)).byId[id];

  void _replace(Score score, {bool front = false}) {
    _ix.replace(score, front: front);
    _changes.scores[score.id] = score;
    if (front) {
      _changes.front.remove(score.id);
      _changes.front.add(score.id);
    }
  }

  List<Setlist> _setlists;
  final List<TrashedScore> _trash;
  final List<TrashedSetlist> _setlistTrash;
  final Map<String, DateTime> _goneScores;
  final Map<String, DateTime> _goneSetlists;

  /// See [LibrarySetlistTrash.recoveredSetlists].
  final Map<String, DateTime> _recoveredSetlists;
  List<MusicLibrary> _libraries;
  final Map<String, DateTime> _goneLibraries;

  /// Uid of the library the menus show ('' for All Libraries). Kept on
  /// this device only.
  String _current;

  /// Each library's recently opened scores (ids, most recent first). All
  /// Libraries uses the order of [scores].
  final Map<String, List<int>> _recents;
  String? activeSetlistId;
  int activePosition;

  /// The setlist opened last, and the 1-based position it was left at:
  /// kept when a score outside it is opened. It may have been deleted since
  /// (see `lastSetlist`). Kept on this device only.
  String? lastSetlistId;
  int lastPosition;

  /// Id of the score open in the reader.
  int? openId;

  /// Inside [batch]: how deep, and whether anything inside it changed.
  int _batchDepth = 0;
  bool _batchChanged = false;

  /// Inside [batch]: something changed that only needs saving.
  bool _batchSave = false;

  /// Bumped on every change, saved or not (opening a score too, which
  /// doesn't rebuild listeners): what's worked out from the library can
  /// be kept until it moves on.
  int get revision => _revision;
  int _revision = 0;

  /// Equal from one look to the next while what the library holds stays
  /// put: its scores, setlists, libraries, Trash, the current library and
  /// which setlist is being played ([touch] counts too). Not
  /// [activePosition]: a listener that doesn't show it can skip the rebuild
  /// as a setlist moves on a piece.
  Object get contentKey => (
    _ix.version ?? _ordered,
    _setlists,
    _libraries,
    _trash.length,
    _setlistTrash.length,
    _current,
    activeSetlistId,
    _touches,
  );

  final _ix = _Indexes();

  /// Scores, most recently opened first.
  List<Score> get scores => (_ix..scores(_scores)).scoresView;

  List<Setlist> get setlists => (_ix..setlists(_setlists)).setlistsView;

  /// Newest first.
  List<TrashedScore> get trash => List.unmodifiable(_trash);

  Setlist? get activeSetlist =>
      _setlists.where((l) => l.id == activeSetlistId).firstOrNull;

  Score? liveScore(int id) => _live(id);

  Score? tryById(int id) =>
      _live(id) ?? _trash.where((t) => t.score.id == id).firstOrNull?.score;

  /// The live score with [uid] (not in the Trash).
  Score? _liveByUid(String uid) => (_ix..scores(_ordered)).byUid[uid];

  Score byId(int id) => tryById(id) ?? (throw StateError('No score $id'));

  Setlist? setlistById(String id) =>
      _setlists.where((l) => l.id == id).firstOrNull;

  int? _nextId;
  int _lastReservedId = 0;

  /// Claim an id before asynchronous file writes. Rebuilding the score
  /// index must not make an in-flight import's id available again.
  int reserveScoreId() {
    final id = nextScoreId;
    _lastReservedId = id;
    _nextId = id + 1;
    return id;
  }

  /// Never one an erased score had, an unfinished sync used, or a PDF has
  /// that this library doesn't know (left by the one a backup replaced):
  /// files, links and loaded markings may still be kept under it.
  int get nextScoreId => _nextId ??=
      [
        _lastReservedId,
        LibraryTrash._lastErasedId,
        _highestPdf(),
        for (final s in _scores) s.id,
        for (final t in _trash) t.score.id,
      ].reduce((a, b) => a > b ? a : b) +
      1;

  /// The highest id with a PDF in the library folder.
  static int _highestPdf() {
    if (!AppStorage.persistent) return 0;
    final dir = Directory(AppStorage.file('scores').path);
    if (!dir.existsSync()) return 0;
    return dir
        .listSync()
        .map((f) => _pdfName.firstMatch(f.path)?.group(1))
        .fold(0, (most, id) => math.max(most, int.tryParse(id ?? '') ?? 0));
  }

  static final _pdfName = RegExp(r'[/\\](\d+)\.pdf$');

  // ── Scores ────────────────────────────────────────────────────────────

  /// [s] as just edited: a uid if it has none, and updatedAt now.
  static Score _edited(Score s) => s.copyWith(
    uid: s.uid.isEmpty ? newUid() : null,
    updatedAt: DateTime.now(),
  );

  /// Replaces the score with [score]'s id.
  void update(Score score) => updateAll([score]);

  void updateAll(Iterable<Score> changed) {
    final byId = {for (final s in changed) s.id: s};
    final now = DateTime.now();
    for (final c in byId.values) {
      final s = _live(c.id);
      if (s == null) continue;
      final fields = changedSections(s, c);
      final updated = _edited(
        (c.uid.isEmpty ? c.copyWith(uid: s.uid) : c).stamped(fields, now),
      );
      _replace(updated);
      if (fields.contains(ScoreSection.document) || s.file != c.file) {
        _Files.invalidate(s.file);
        _Files.invalidate(c.file);
        documentChanged?.call(s.id);
      }
    }
    _changed(reconcile: false);
  }

  /// Adds [score] (a new import goes into the current library).
  void add(Score score) {
    final home = _home;
    final into = score.libraries.isEmpty && home.isNotEmpty
        ? score.copyWith(libraries: [home])
        : score;
    final added = _edited(into).stamped(ScoreSection.values, DateTime.now());
    final existing = _live(added.id);
    if (existing != null ||
        _changes.erased.containsKey(added.id) ||
        _goneScores.containsKey(added.uid)) {
      _changes.reconcile = true;
    }
    _goneScores.remove(added.uid);
    if (_nextId != null && added.id >= _nextId!) _nextId = added.id + 1;
    _replace(added, front: true);
    _Files.invalidate(into.file);
    documentChanged?.call(score.id);
    _changed(reconcile: false);
  }

  /// Marks [id] open and most recently opened, in the current library's
  /// recents too. (Not an edit: opening doesn't change what syncs.)
  ///
  /// Saved, but listeners aren't rebuilt: nothing on screen as a score
  /// opens shows when it was opened. Lists that do (recent first) see
  /// [revision] move on and catch up the next time they show.
  ///
  /// Not [recent] (a piece reached in a setlist: the user opened the
  /// setlist, not this score): only marked open, its place among the
  /// recents and its opened time left as they were ([LastPlayed] has it).
  void opened(int id, {bool recent = true}) {
    final s = _live(id);
    openId = id;
    if (s == null) return;
    if (!recent) {
      LastPlayed.inSetlist(this, id);
      _saveQuietly();
      return;
    }
    if (_current.isNotEmpty) {
      final recent = _recents.putIfAbsent(_current, () => [])
        ..remove(id)
        ..insert(0, id);
      if (recent.length > 200) recent.removeLast();
    }
    _replace(s.copyWith(openedAt: DateTime.now()), front: true);
    _saveQuietly();
  }

  // ── Saving ────────────────────────────────────────────────────────────

  static void Function(int? id)? documentChanged;

  /// PDFs in the library folder are about to be replaced or deleted (sync,
  /// a restore): what only keeps them open for later lets go of them.
  static void Function()? filesReplacing;

  void _changed({bool reconcile = true}) {
    if (reconcile) _changes.reconcile = true;
    _revision++;
    if (_batchDepth > 0) {
      _batchChanged = true;
      return;
    }
    _schedule();
    notifyListeners();
  }

  /// Saves a change nothing listening needs to see at once (see
  /// [opened]). Inside [batch], the batch's save takes it along.
  void _saveQuietly() {
    _revision++;
    if (_batchDepth > 0) {
      _batchSave = true;
      return;
    }
    _schedule();
  }

  /// Runs [changes] (several updates at once) with one save and one
  /// rebuild of everything listening, at the end, instead of one each.
  void batch(VoidCallback changes) {
    _batchDepth++;
    try {
      changes();
    } finally {
      _batchDepth--;
      if (_batchDepth == 0) {
        final save = _batchSave;
        _batchSave = false;
        if (_batchChanged) {
          _batchChanged = false;
          _changed(reconcile: false);
        } else if (save) {
          _schedule();
        }
      }
    }
  }

  /// Takes [fresh]'s scores, setlists and libraries in place, keeping
  /// which score is open, and rebuilds listeners without saving: a score
  /// window picking up what the main app saved.
  /// Scores whose pages the main app edited get a new [revisionOf], as
  /// there, so what shows them opens the new PDF.
  void adopt(Library fresh) {
    _adopt(this, fresh);
    notifyListeners();
  }

  /// Rebuilds listeners after an outside change (e.g. ink on a score).
  void touch() {
    _touches++;
    _changed(reconcile: false);
  }

  int _touches = 0;

  /// The library as one JSON document (sharing, tests).
  Map<String, Object?> toJson() => _libraryToJson(this);

  /// Loads the saved library (`library.db`) into [shared], or starts a
  /// new, empty one on first run (the reader then points at Import).
  static Future<void> load() => _load();

  /// Makes [l] the library ([shared]) and saves it, waiting until it's
  /// written: what it lacks is deleted from what's saved.
  static Future<void> replaceWith(Library l) async {
    shared = l;
    final store = _store;
    if (store == null) return;
    store.schedule(l);
    await store.flush();
  }

  /// Saves what's pending and closes the database (before its file is
  /// replaced, as by a restore). [load] opens it again.
  static Future<void> close() => _close();

  /// A score window: takes what the main app saved since the last look.
  /// Whether that was anything, a score's documents (ink…) included.
  static Future<bool> reloadIfChanged() => _reloadIfChanged();

  /// Reads the library saved in [file] (sync's reader, on its own
  /// isolate). A [copy] of it (unpacked from a backup) may be from an
  /// older version of the app: its tables are brought up to date first.
  static Future<Library> readFrom(File file, {bool copy = false}) =>
      _readFrom(file, copy: copy);

  /// The saved library's database (search, the text index), or null
  /// while nothing is saved (as in tests).
  static db.LibraryDb? get database => _store?.base;

  /// Writes a consistent copy of the saved library to [to] (backups);
  /// false when the library isn't saved (as in tests).
  static Future<bool> copySavedTo(File to) => _copySavedTo(to);

  /// Absolute path of [s]'s PDF (its parent's for an item), or null for an
  /// asset.
  static String? pathOf(Score s) {
    final f = _fileOf(s);
    if (f == null || f.startsWith('asset:') || !AppStorage.persistent) {
      return null;
    }
    final file = AppStorage.file(f);
    return _Files.exists(f, file) ? file.path : null;
  }

  /// Bumped by [invalidateFiles]: what's worked out from the PDFs on disk
  /// (a thumbnail's version) is out of date.
  static int get filesGeneration => _Files.generation;

  static int fileVersion(Score score) => _Files.version(_fileOf(score));

  static bool fileChecked(Score score) {
    if (!AppStorage.persistent) return true;
    final f = _fileOf(score);
    return f == null || f.startsWith('asset:') || _Files.known(f) != null;
  }

  /// Prime the file cache in bounded batches outside widget builds.
  static Future<void> warmFiles(Iterable<Score> scores) => _Files.warm(scores);

  /// Forgets which PDFs were found (kept, see [pathOf] and [isMissing]),
  /// after files were written, replaced or deleted outside the library's
  /// own changes (which do this already: imports, deletions, sync, a
  /// restore, page edits).
  static void invalidateFiles() => _Files.forget();

  /// [s]'s PDF belongs in the library folder but isn't there (deleted,
  /// or an item whose parent left the library): it can't be shown,
  /// shared or synced. Never for a bundled asset, or without storage.
  static bool isMissing(Score s) {
    if (!AppStorage.persistent) return false;
    final f = _fileOf(s);
    if (f == null) return s.isItem;
    if (f.startsWith('asset:')) return false;
    return !_Files.exists(f);
  }

  static final _revisions = <int, int>{};

  /// Bumped each time score [id]'s PDF is rewritten (page edits), so open
  /// views reload it.
  static int revisionOf(int id) => _revisions[id] ?? 0;
  static void bumpRevision(int id) {
    _revisions[id] = revisionOf(id) + 1;
    _Files.invalidate(shared._live(id)?.file);
    documentChanged?.call(id);
  }

  /// Asset name of [s]'s PDF when it isn't a file: its own, else the
  /// bundled test score (the sample library's, which has no files). A
  /// file that should be there and isn't is [isMissing], not this.
  static String assetOf(Score s) {
    final f = _fileOf(s);
    return f != null && f.startsWith('asset:')
        ? f.substring(6)
        : sample.testScoreAsset;
  }
}
