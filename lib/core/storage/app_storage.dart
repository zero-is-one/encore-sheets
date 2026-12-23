import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import 'db/docs_db.dart';
import 'db/library_db.dart' show LibraryDb;
import 'docs_writes.dart';
import 'save_trouble.dart';

export 'docs_writes.dart' show DocsRunner;

/// Where the app keeps its files: JSON documents (settings and the like),
/// the score PDFs, and the library's database, which holds the library
/// and the documents of scores ([DocsDb]: marks, ink, practice…). Until
/// [init] runs (as in tests) nothing is read or written and every
/// document starts empty.
///
/// Documents in the database are read here, synchronously, and saved
/// through the library's background connection ([useRunner]) once the
/// library is open, so a save never waits on the disk on the UI thread.
abstract final class AppStorage {
  static Directory? _root;
  static final Map<String, Timer> _pending = {};

  /// Each document's newest unsaved version: a map, [PendingParts], or
  /// null when its rows are still to be deleted (that failed at first).
  static final Map<String, Object?> _latest = {};

  /// Documents being written now (still read from here until they land),
  /// and each document's queue of writes: one at a time per file, so two
  /// saves never share its temporary file.
  static final Map<String, Object?> _saving = {};
  static final Map<String, Future<void>> _queue = {};

  /// Documents whose rows are being deleted (read as missing meanwhile).
  static final Map<String, int> _removing = {};

  /// The library folder, or null when running in memory.
  static Directory? get root => _root;

  static bool get persistent => _root != null;

  /// The open database, for reading many scores' documents at once
  /// ([WrittenText]); [unsaved] ones are newer than what it has.
  static DocsDb? get docs => _docs;

  /// The names of the documents with a change (or a delete) still to be
  /// saved: [read] gives them as they are now.
  static Set<String> get unsaved => {
    ..._latest.keys,
    ..._saving.keys,
    ..._removing.keys,
  };

  /// Saves and deletes are dropped: a score window (`WindowMode`) only
  /// reads what the main app saves.
  static bool readOnly = false;

  /// Opens (and creates) the app's library folder, or [dir] if given.
  static Future<void> init({Directory? dir}) async {
    await locate(dir: dir);
    openDatabase();
  }

  /// Finds (and creates) the library folder without opening its database
  /// (launch looks at the file first, see `LibraryRecovery.open`).
  static Future<void> locate({Directory? dir}) async {
    final base = dir ?? await getApplicationSupportDirectory();
    final root = Directory('${base.path}${Platform.pathSeparator}library');
    await root.create(recursive: true);
    _root = root;
  }

  static DocsDb? _docs;
  static DocsBatcher? _batcher;

  /// Opens the documents kept in the library's database (again after
  /// [closeDatabase]).
  static void openDatabase() {
    _docs?.close();
    _docs = readOnly && databaseMissing
        ? null
        : DocsDb.open(file(LibraryDb.fileName).path, readOnly: readOnly);
  }

  /// There's no library's database: opening it would make an empty one.
  static bool get databaseMissing {
    final f = file(LibraryDb.fileName);
    return !f.existsSync() || f.lengthSync() == 0;
  }

  /// Closes the documents' database (before its file is replaced, or
  /// when an isolate that opened it is done).
  static void closeDatabase() {
    _docs?.close();
    _docs = null;
  }

  /// Saves documents kept in the database with [run] (the library's
  /// background connection), saves planned together in one transaction;
  /// null: here, on this isolate. Waits for saves under way first.
  static Future<void> useRunner(DocsRunner? run) async {
    final old = _batcher;
    _batcher = run == null ? null : DocsBatcher(run);
    await old?.idle();
  }

  /// Forgets the folder (tests).
  @visibleForTesting
  static void reset() {
    for (final t in _pending.values) {
      t.cancel();
    }
    _pending.clear();
    _latest.clear();
    _saving.clear();
    _queue.clear();
    _removing.clear();
    SaveTrouble.shared.reset();
    beforeFlush.clear();
    flushers.clear();
    _batcher = null;
    closeDatabase();
    _root = null;
    readOnly = false;
  }

  /// The folder beside the library's for scores another device shares while
  /// playing together (see `SharedScores`), as a path from [root]: not part
  /// of the library, so not in its backups or sync either.
  static const sharedFolder = '../ensemble';

  static final _sharedDoc = RegExp(r'^\w+/-\d+$');

  /// Document [name] is about a shared score (they have negative ids):
  /// kept in [sharedFolder], never in the library's database, and not a
  /// change to the library.
  static bool _isShared(String name) => _sharedDoc.hasMatch(name);

  static bool _inDb(String name) => !_isShared(name) && DocsDb.handles(name);

  static File _jsonFile(String name) =>
      file(_isShared(name) ? '$sharedFolder/docs/$name.json' : '$name.json');

  /// [relative] ("scores/3.pdf") inside the library folder.
  static File file(String relative) {
    final root = _root;
    if (root == null) throw StateError('Storage is not initialised');
    return File('${root.path}/$relative');
  }

  /// A pending version of [name] as a map.
  static Map<String, Object?>? _whole(Object? v) => switch (v) {
    PendingParts() => v.whole(),
    _ => v as Map<String, Object?>?,
  };

  /// Reads document [name] ("library" → library.json); null if missing or
  /// unreadable.
  static Map<String, Object?>? read(String name) {
    for (final m in [_latest, _saving]) {
      if (m.containsKey(name)) return _whole(m[name]);
    }
    final root = _root;
    if (root == null || _removing.containsKey(name)) return null;
    final docs = _docs;
    if (docs != null && _inDb(name)) {
      try {
        return docs.read(name, DocsDb.hasFile(name) ? _readFile(name) : null);
      } on Object catch (e) {
        debugPrint('Could not read $name: $e');
        return null;
      }
    }
    return _readFile(name);
  }

  /// Page [page] of score [id]'s ink alone (`ink/<id>`'s `"<page>"`),
  /// without reading the others; null if it has none.
  static List<Object?>? readInkPage(int id, int page) =>
      _readInkPart(id, '$page', (docs) => docs.readInkPage(id, page));

  /// The layers of score [id]'s own saved with its ink (`ink/<id>`'s
  /// `layers`), without reading the ink; null if it has none.
  static List<Object?>? readInkLayers(int id) =>
      _readInkPart(id, 'layers', (docs) => docs.readInkLayers(id));

  static List<Object?>? _readInkPart(
    int id,
    String key,
    List<Object?>? Function(DocsDb docs) saved,
  ) {
    final name = 'ink/$id';
    for (final m in [_latest, _saving]) {
      if (!m.containsKey(name)) continue;
      return switch (m[name]) {
        final PendingParts p => p.part(key) as List<Object?>?,
        final Map<String, Object?> j => j[key] as List<Object?>?,
        _ => null,
      };
    }
    if (_isShared(name)) return read(name)?[key] as List<Object?>?;
    final docs = _docs;
    if (_root == null || docs == null || _removing.containsKey(name)) {
      return null;
    }
    try {
      return saved(docs);
    } on Object catch (e) {
      debugPrint('Could not read $name: $e');
      return null;
    }
  }

  /// Ids of the scores whose ink may be on layer [layer]: those saved with
  /// some, and those with ink still waiting to be saved.
  static Set<int> scoresWithInkOn(int layer) => {
    ...?_docs?.scoresWithInkOn(layer),
    for (final m in [_latest, _saving])
      for (final MapEntry(key: name, :value) in m.entries)
        if (value != null && name.startsWith('ink/'))
          ?int.tryParse(name.substring(4)),
  };

  /// Ids of the scores whose marks may hold [text] (a name in them): those
  /// saved with it, and those with marks still waiting to be saved.
  static Set<int> scoresWithMarks(String text) => {
    ...?_docs?.scoresWithMarks(text),
    for (final m in [_latest, _saving])
      for (final MapEntry(key: name, :value) in m.entries)
        if (value != null && name.startsWith('marks/'))
          ?int.tryParse(name.substring(6)),
  };

  static Map<String, Object?>? _readFile(String name) {
    final f = _jsonFile(name);
    if (!f.existsSync()) return null;
    try {
      return (jsonDecode(f.readAsStringSync()) as Map).cast<String, Object?>();
    } on Object catch (e) {
      debugPrint('Could not read $name.json: $e');
      return null;
    }
  }

  /// Saves document [name] shortly (writes within half a second collapse
  /// into one).
  static void write(String name, Map<String, Object?> json) => _put(name, json);

  /// Saves document [name] shortly, like [write], when only its parts
  /// [keys] changed: pages of ink (`"3"`), entries of the map kept a row
  /// per entry (the logbook's days…). [whole] gives all of it and [part]
  /// one part, as they are when the save happens: nothing is built
  /// until then, and only the changed parts are.
  static void writeParts(
    String name, {
    required Map<String, Object?> Function() whole,
    required Object? Function(String key) part,
    required Iterable<String> keys,
  }) => _put(
    name,
    PendingParts(
      whole,
      part,
      _inDb(name) && DocsDb.savesParts(name) ? {...keys} : null,
    ).after(_unsaved(name)),
  );

  /// The newest unsaved version of [name], an empty one while its rows
  /// are still to be deleted; null when there's none.
  static Object? _unsaved(String name) => _latest.containsKey(name)
      ? _latest[name] ?? const <String, Object?>{}
      : null;

  static void _put(String name, Object pending) {
    if (_root == null || readOnly) return;
    if (!_isShared(name)) {
      if (!name.startsWith('sync')) {
        _revision++;
        if (name != 'prefs') _edits++;
      }
      for (final w in onWrite) {
        w(name);
      }
    }
    _latest[name] = pending;
    _later(name);
  }

  static void _later(String name) {
    _pending[name]?.cancel();
    _pending[name] = Timer(
      const Duration(milliseconds: 400),
      () => unawaited(_flush(name)),
    );
  }

  /// Whether document [name] has a version still to be written, also while
  /// an older one is.
  static bool hasNewer(String name) => _latest.containsKey(name);

  static int _revision = 0;

  /// Counts a change saved somewhere other than a document (the library's
  /// database) in [revision].
  static void noteChange() {
    _revision++;
    _edits++;
  }

  /// As [revision], for sync: with the documents deleted ([removals]), but
  /// without the preferences, which every [flush] writes.
  static int get edits => _edits + _removals;
  static int _edits = 0;

  /// Run by [flush] after the documents: savers of their own (the
  /// library's database) writing what's pending.
  static final List<Future<void> Function()> flushers = [];

  /// Goes up with each document written (except sync's own), so a reader
  /// can tell whether anything changed since it read.
  static int get revision => _revision;

  /// Goes up with each document deleted, which [revision] doesn't count.
  static int get removals => _removals;
  static int _removals = 0;

  /// Told of each [write] (or [writeParts]) before it's taken: the
  /// document's name. (Sync dates the parts of scores this way.)
  static final List<void Function(String name)> onWrite = [];

  /// Told, as each document kept in the database is saved, of the rows
  /// that changed in it (maybe none) (sync dates the parts of scores this way).
  static final List<void Function(String name, List<DocChange> changes)>
  onSaved = [];

  /// Run by [flush] first, so documents kept up to date by hand (such as
  /// preferences) are written too.
  static final List<void Function()> beforeFlush = [];

  /// Writes every pending document now (those in the database in one
  /// transaction), and waits for writes already under way. What couldn't
  /// be saved, just now or before, is tried once more.
  static Future<void> flush() async {
    for (final f in beforeFlush) {
      f();
    }
    for (final name in [..._pending.keys]) {
      _pending.remove(name)?.cancel();
      unawaited(_flush(name));
    }
    await Future.wait([..._queue.values]);
    for (final f in [...flushers]) {
      await f();
    }
    if (SaveTrouble.shared.unsaved) await SaveTrouble.shared.retryNow();
  }

  /// Queues a write of [name]'s latest version after any write of it
  /// already under way.
  static Future<void> _flush(String name) {
    _pending.remove(name)?.cancel();
    if (_docs == null && _inDb(name) && _latest.containsKey(name)) {
      // The database is being replaced (a restore): saved once it's open
      // again, or dropped with it ([discardPending]).
      _later(name);
      return Future.value();
    }
    return _enqueue(name, () async {
      try {
        await _write(name);
        SaveTrouble.shared.saved(_key(name));
      } on Object catch (e, stack) {
        _failed(name, e, stack);
      }
    });
  }

  /// [name] as [SaveTrouble] knows it.
  static Object _key(String name) => (AppStorage, name);

  /// Saving or deleting [name] failed: tried until it works, with the
  /// newest version there is by then.
  static void _failed(String name, Object e, StackTrace stack) =>
      SaveTrouble.shared.failed(
        _key(name),
        'saving ${name.split('/').first}',
        e,
        stack,
        () => _flush(name),
      );

  /// Runs [task] after the queued writes of [name].
  static Future<void> _enqueue(String name, Future<void> Function() task) {
    final done = (_queue[name] ?? Future<void>.value()).then((_) async {
      try {
        await task();
      } on Object catch (e) {
        debugPrint('Could not write $name: $e');
      }
    });
    _queue[name] = done;
    unawaited(
      done.then((_) {
        if (identical(_queue[name], done)) _queue.remove(name);
      }),
    );
    return done;
  }

  /// Runs [statements] through the background connection when there is
  /// one, else here.
  static Future<void> _run(DocsDb docs, List<DocStatement> statements) {
    final b = _batcher;
    if (b != null) return b.submit(statements);
    docs.apply(statements);
    return Future.value();
  }

  static Future<void> _write(String name) async {
    final root = _root;
    if (root == null || !_latest.containsKey(name)) return;
    final pending = _latest.remove(name);
    _saving[name] = pending;
    final docs = _docs;
    try {
      // Kept in the database (whole, or but for what goes to the file).
      Map<String, Object?>? out;
      if (docs == null && _inDb(name)) {
        // Closed just now: never to a file instead.
        throw StateError('The database is closed');
      }
      if (pending == null) {
        if (docs != null) await _run(docs, docs.planRemove(name));
        return;
      }
      if (docs != null && _inDb(name)) {
        // Planned now, before any wait, so saves flushed together run in
        // one transaction.
        final plan = switch (pending) {
          PendingParts(keys: _?) => docs.planParts(name, pending.parts()),
          _ => docs.plan(name, _whole(pending)!),
        };
        await _run(docs, plan.statements);
        for (final f in [...onSaved]) {
          f(name, plan.changes);
        }
        out = plan.file;
        if (out == null) return;
      } else {
        out = _whole(pending);
      }
      final f = _jsonFile(name);
      await f.parent.create(recursive: true);
      final tmp = File('${f.path}.tmp');
      await tmp.writeAsString(jsonEncode(out));
      await tmp.rename(f.path);
    } on Object {
      docs?.forget();
      // Dropped meanwhile ([remove], [discardPending]): not brought back.
      if (!_saving.containsKey(name)) return;
      // Kept for the next write (with what a newer version changes).
      final newer = _latest[name];
      if (!_latest.containsKey(name)) {
        _latest[name] = pending;
      } else if (newer is PendingParts) {
        _latest[name] = newer.after(pending ?? const <String, Object?>{});
      }
      rethrow;
    } finally {
      if (identical(_saving[name], pending)) _saving.remove(name);
    }
  }

  /// Drops unsaved writes (after the files were replaced by a restore).
  static void discardPending() {
    for (final t in _pending.values) {
      t.cancel();
    }
    _pending.clear();
    final dropped = {..._latest.keys, ..._saving.keys};
    _latest.clear();
    _saving.clear();
    _removing.clear();
    for (final name in dropped) {
      SaveTrouble.shared.saved(_key(name));
    }
  }

  /// Deletes document [name].
  static void remove(String name) {
    if (readOnly) return;
    _removals++;
    _pending.remove(name)?.cancel();
    _latest.remove(name);
    _saving.remove(name);
    SaveTrouble.shared.saved(_key(name));
    final root = _root;
    if (root == null) return;
    final f = _jsonFile(name);
    void delete() {
      if (f.existsSync()) f.deleteSync();
      final docs = _docs;
      if (docs == null || !_inDb(name)) return;
      final b = _batcher;
      if (b == null) {
        docs.remove(name);
        return;
      }
      // Read as missing until the rows are gone.
      _removing[name] = (_removing[name] ?? 0) + 1;
      unawaited(
        b
            .submit(docs.planRemove(name))
            .catchError((Object e, StackTrace stack) {
              docs.forget();
              if (_docs != docs) return;
              // What's written anew meanwhile replaces it whole.
              final newer = _latest[name];
              if (newer is PendingParts) {
                _latest[name] = newer.after(const <String, Object?>{});
              } else {
                _latest.putIfAbsent(name, () => null);
              }
              _failed(name, e, stack);
            })
            .whenComplete(() {
              final n = (_removing[name] ?? 1) - 1;
              if (n <= 0) {
                _removing.remove(name);
              } else {
                _removing[name] = n;
              }
            }),
      );
    }

    delete();
    // A write under way would bring it back: delete it again after.
    if (_queue.containsKey(name)) {
      unawaited(
        _enqueue(name, () async {
          if (!_latest.containsKey(name)) delete();
        }),
      );
    }
  }
}
