part of 'library.dart';

// Opening, reading and closing the saved library ([LibraryStore]).

/// Saves [Library.shared]; null while nothing is saved (as in tests).
LibraryStore? _store;

/// [db.LibraryDb.dataVersion] when a score window last read the library,
/// and [LibraryStoreRead.savedMark] then: documents and the text index
/// share the file, so a new data version alone doesn't mean the library
/// changed.
int? _seenVersion;
String? _seenMark;

File get _dbFile => AppStorage.file(db.LibraryDb.fileName);

Future<void> _load() async {
  await _close();
  await EarlierVersions.shared.load();
  PdfSources.shared.load();
  ValueMerges.shared.load();
  if (!AppStorage.persistent) {
    Library.shared = Library._(scores: const [], setlists: const []);
    return;
  }
  if (!AppStorage.readOnly) {
    LibraryTrash._spendIdsAhead();
    for (final folder in ['scores', 'papers']) {
      await finishReplacing(Directory(AppStorage.file(folder).path));
    }
  }
  // Only the app itself starts a library, or finishes putting one in place:
  // until then a background backup has none to save.
  if (AppStorage.readOnly &&
      (LibraryArrival.isHere || AppStorage.databaseMissing)) {
    Library.shared = Library._(scores: const [], setlists: const []);
    return;
  }
  final store = LibraryStore(
    db.LibraryDb.open(_dbFile, readOnly: AppStorage.readOnly),
  );
  _store = store;
  if (!AppStorage.flushers.contains(_flushStore)) {
    AppStorage.flushers.add(_flushStore);
  }
  // Before reading: what's saved meanwhile is looked at again.
  final seen = AppStorage.readOnly
      ? (await store.base.dataVersion(), await store.savedMark())
      : null;
  final saved = await _readAtLaunch(store, _dbFile);
  if (seen != null) {
    _seenVersion = seen.$1;
    _seenMark = seen.$2;
  } else {
    // Documents (marks, ink…) save through this connection too: off the
    // UI isolate, those flushed together in one transaction. (One asked
    // for here: the batch's own hides a full disk behind its failed
    // rollback.)
    await AppStorage.useRunner(
      (statements) => store.base.transaction(
        () => store.base.batch((b) {
          for (final (sql, args) in statements) {
            b.customStatement(sql, args);
          }
        }),
      ),
    );
  }
  final arrived = !AppStorage.readOnly && LibraryArrival.isHere;
  if (saved != null) {
    Library.shared = saved.._eraseLeftFiles();
    if (arrived) saved._restartTrash();
    saved.purgeExpired();
    EarlierVersions.shared.purgeExpired();
    await EarlierVersions.shared.settleLeft();
    if (!AppStorage.readOnly) store.indexInBackground(Library.shared);
    // (A recovery isn't over yet: see `LibraryRecovery`.)
    if (arrived && LibraryArrival.read(AppStorage.root!.path)?.aside == null) {
      await store.flush();
      if (!SaveTrouble.shared.unsaved) LibraryArrival.done();
    }
    return;
  }
  Library.shared = Library._(scores: const [], setlists: const []);
  Library.shared._changed();
}

/// Keep the startup animation responsive on large collections. The main
/// connection performs migration first. Only plain model data crosses back.
Future<Library?> _readAtLaunch(LibraryStore store, File file) async {
  final count = await store.base
      .customSelect('SELECT count(*) AS n FROM scores')
      .getSingle();
  if (count.read<int>('n') < 1000) return store.read();
  final result = await _readSnapshot(file);
  store._values.addAll(result.values);
  store._saved = result.saved;
  store._owner = result.library;
  store._full = result.library == null;
  return result.library;
}

Future<({Library? library, _Saved saved, Map<String, Map<String, int>> values})>
_readSnapshot(File file) => Isolate.run(() async {
  final reader = LibraryStore(
    db.LibraryDb.open(file, readOnly: true, background: false),
  );
  try {
    final library = await reader.read();
    // Build the id and uid indexes on the same worker.
    if (library != null) library._ix.scores(library._ordered);
    return (library: library, saved: reader._saved, values: reader._values);
  } finally {
    await reader.close();
  }
});

Future<void> _flushStore() => _store?.flush() ?? Future.value();

extension _LibrarySaving on Library {
  /// Saves this soon, if it's the library in use: work that ends after a
  /// restore must not save the old one over it.
  void _schedule() {
    if (_replaced || !identical(this, Library._shared)) return;
    _store?.schedule(this);
  }
}

Future<void> _close() async {
  Library._shared._replaced = true;
  final store = _store;
  _store = null;
  _seenVersion = null;
  _seenMark = null;
  if (store == null) return;
  if (!AppStorage.readOnly) await AppStorage.useRunner(null);
  await store.flush();
  await store.close();
}

Future<bool> _reloadIfChanged() async {
  final store = _store;
  if (store == null) return false;
  try {
    final version = await store.base.dataVersion();
    if (version == _seenVersion) return false;
    final mark = await store.savedMark();
    if (mark != _seenMark) {
      final fresh = await store.read();
      if (!identical(store, _store)) return false;
      if (fresh != null) Library.shared.adopt(fresh);
    }
    // Only now: failing that, the next look tries again.
    _seenVersion = version;
    _seenMark = mark;
    return true;
  } on Object catch (e) {
    debugPrint('Could not reload the library: $e');
    return false;
  }
}

Future<Library> _readFrom(File file, {required bool copy}) async {
  if (!file.existsSync()) {
    return Library._(scores: const [], setlists: const []);
  }
  final store = LibraryStore(
    db.LibraryDb.open(file, readOnly: !copy, background: false),
  );
  try {
    return await store.read() ??
        Library._(scores: const [], setlists: const []);
  } finally {
    await store.base.close();
  }
}

Future<bool> _copySavedTo(File to) async {
  final store = _store;
  if (store == null) return false;
  await store.flush();
  try {
    await store.base.copyTo(to);
  } on Object catch (e, stack) {
    if (AppStorage.readOnly ||
        !LibraryCheck.isCorrupt(e) ||
        await LibraryCheck.problemIn(_dbFile) != null) {
      rethrow;
    }
    // All but the search indexes is sound.
    ErrorLog.record('copying the library', e, stack);
    await store.renewSearch(Library.shared);
    await store.base.copyTo(to);
  }
  return true;
}
