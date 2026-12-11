import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import 'db/docs_db.dart';
import 'db/library_db.dart' show LibraryDb;

/// Where the app keeps its files: JSON documents (settings and the like),
/// the score PDFs, and the library's database, which holds the library
/// and the documents of scores ([DocsDb]: marks, ink, practice…). Until [init] runs (as in tests) nothing is
/// read or written and every document starts empty.
abstract final class AppStorage {
  static Directory? _root;
  static final Map<String, Timer> _pending = {};
  static final Map<String, Object?> _latest = {};

  /// Documents being written now (still read from here until they land),
  /// and each document's queue of writes: one at a time per file, so two
  /// saves never share its temporary file.
  static final Map<String, Object?> _saving = {};
  static final Map<String, Future<void>> _queue = {};

  /// The library folder, or null when running in memory.
  static Directory? get root => _root;

  static bool get persistent => _root != null;

  /// Saves and deletes are dropped: a score window (`WindowMode`) only
  /// reads what the main app saves.
  static bool readOnly = false;

  /// Opens (and creates) the app's library folder, or [dir] if given.
  static Future<void> init({Directory? dir}) async {
    final base = dir ?? await getApplicationSupportDirectory();
    final root = Directory('${base.path}${Platform.pathSeparator}library');
    await root.create(recursive: true);
    _root = root;
    openDatabase();
  }

  static DocsDb? _docs;

  /// Opens the documents kept in the library's database (again after
  /// [closeDatabase]).
  static void openDatabase() {
    _docs?.close();
    _docs = DocsDb.open(file(LibraryDb.fileName).path, readOnly: readOnly);
  }

  /// Closes the documents' database (before its file is replaced, or
  /// when an isolate that opened it is done).
  static void closeDatabase() {
    _docs?.close();
    _docs = null;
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
    beforeFlush.clear();
    flushers.clear();
    closeDatabase();
    _root = null;
    readOnly = false;
  }

  /// [relative] ("scores/3.pdf") inside the library folder.
  static File file(String relative) {
    final root = _root;
    if (root == null) throw StateError('Storage is not initialised');
    return File('${root.path}/$relative');
  }

  /// Reads document [name] ("library" → library.json); null if missing or
  /// unreadable.
  static Map<String, Object?>? read(String name) {
    for (final m in [_latest, _saving]) {
      if (m.containsKey(name)) return m[name] as Map<String, Object?>?;
    }
    final root = _root;
    if (root == null) return null;
    final docs = _docs;
    if (docs != null && DocsDb.handles(name)) {
      try {
        return docs.read(name, DocsDb.hasFile(name) ? _readFile(name) : null);
      } on Object catch (e) {
        debugPrint('Could not read $name: $e');
        return null;
      }
    }
    return _readFile(name);
  }

  static Map<String, Object?>? _readFile(String name) {
    final f = file('$name.json');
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
  static void write(String name, Map<String, Object?> json) {
    if (_root == null || readOnly) return;
    if (!name.startsWith('sync')) _revision++;
    for (final w in onWrite) {
      w(name, () => read(name), json);
    }
    _latest[name] = json;
    _pending[name]?.cancel();
    _pending[name] = Timer(
      const Duration(milliseconds: 400),
      () => unawaited(_flush(name)),
    );
  }

  static int _revision = 0;

  /// Counts a change saved somewhere other than a document (the library's
  /// database) in [revision].
  static void noteChange() => _revision++;

  /// Run by [flush] after the documents: savers of their own (the
  /// library's database) writing what's pending.
  static final List<Future<void> Function()> flushers = [];

  /// Goes up with each document written (except sync's own), so a reader
  /// can tell whether anything changed since it read.
  static int get revision => _revision;

  /// Told of each [write] before it's taken: the document's name, a way to
  /// read its version until now (null if none), and the new one. (Sync
  /// dates the parts of scores this way.)
  static final List<
    void Function(
      String name,
      Map<String, Object?>? Function() before,
      Map<String, Object?> after,
    )
  >
  onWrite = [];

  /// Told, as each document kept in the database is saved, of the rows
  /// that changed in it (maybe none) (sync dates the parts of scores this way).
  static final List<void Function(String name, List<DocChange> changes)>
  onSaved = [];

  /// Run by [flush] first, so documents kept up to date by hand (such as
  /// preferences) are written too.
  static final List<void Function()> beforeFlush = [];

  /// Writes every pending document now, and waits for writes already
  /// under way.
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
  }

  /// Queues a write of [name]'s latest version after any write of it
  /// already under way.
  static Future<void> _flush(String name) {
    _pending.remove(name);
    return _enqueue(name, () => _write(name));
  }

  /// Runs [task] after the queued writes of [name]. A failure is logged,
  /// and the document is written again with the next save or [flush].
  static Future<void> _enqueue(String name, Future<void> Function() task) {
    final done = (_queue[name] ?? Future<void>.value()).then((_) async {
      try {
        await task();
      } on Object catch (e) {
        debugPrint('Could not save $name.json: $e');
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

  static Future<void> _write(String name) async {
    final root = _root;
    if (root == null || !_latest.containsKey(name)) return;
    final json = _latest.remove(name);
    _saving[name] = json;
    try {
      // Kept in the database (whole, or but for what goes to the file).
      final docs = _docs;
      var out = json;
      if (docs != null && DocsDb.handles(name) && json is Map) {
        final changes = <DocChange>[];
        out = docs.write(name, json.cast<String, Object?>(), changes: changes);
        for (final f in [...onSaved]) {
          f(name, changes);
        }
        if (out == null) return;
      }
      final f = File('${root.path}/$name.json');
      await f.parent.create(recursive: true);
      final tmp = File('${f.path}.tmp');
      await tmp.writeAsString(jsonEncode(out));
      await tmp.rename(f.path);
    } on Object {
      // Keep it for the next write, unless a newer version is waiting.
      _latest.putIfAbsent(name, () => json);
      rethrow;
    } finally {
      if (identical(_saving[name], json)) _saving.remove(name);
    }
  }

  /// Drops unsaved writes (after the files were replaced by a restore).
  static void discardPending() {
    for (final t in _pending.values) {
      t.cancel();
    }
    _pending.clear();
    _latest.clear();
    _saving.clear();
  }

  /// Deletes document [name].
  static void remove(String name) {
    if (readOnly) return;
    _pending.remove(name)?.cancel();
    _latest.remove(name);
    _saving.remove(name);
    final root = _root;
    if (root == null) return;
    final f = File('${root.path}/$name.json');
    void delete() {
      if (f.existsSync()) f.deleteSync();
      if (DocsDb.handles(name)) _docs?.remove(name);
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
