import 'dart:convert';

import 'package:sqlite3/sqlite3.dart';

/// A map inside a document whose entries are kept as rows of their own:
/// document [doc]'s key [key].
typedef _Split = ({String doc, String key});

/// A row a save changed: for a score's document its id, for a map kept a
/// row per entry ([DocsDb]) the entry's key; and its JSON before and
/// after (null: none).
typedef DocChange = ({String key, String? before, String? after});

/// The documents kept in the library's database (`library.db`) instead of
/// JSON files, read and written through `AppStorage` like the others:
///
/// - `marks/<id>` and `practice/<id>`: a row per score (`score_docs`);
/// - `ink/<id>`: a row per page (`ink_pages`), so a stroke rewrites its
///   page only;
/// - the `scores` of `midi` and the `displayByScore` of `prefs`: a row
///   per score (`doc_entries`); the rest of those stays in their files;
/// - `logbook`: a row per day, and one for the rest.
///
/// A save writes only the rows whose JSON changed. Synchronous: each call
/// reads or writes a few small rows by key.
class DocsDb {
  DocsDb._(this._db);

  /// Opens the database at [path] (creating its tables unless
  /// [readOnly]).
  factory DocsDb.open(String path, {bool readOnly = false}) {
    final db = sqlite3.open(path)
      ..execute('PRAGMA busy_timeout = 5000')
      ..execute('PRAGMA journal_mode = WAL')
      ..execute('PRAGMA synchronous = NORMAL');
    if (readOnly) {
      db.execute('PRAGMA query_only = ON');
    } else {
      db.execute(_schema);
    }
    return DocsDb._(db);
  }

  final Database _db;

  /// Rows as last read or written (key → JSON), by what they belong to
  /// (`ink/<id>`'s pages, a split map's entries), so a save compares
  /// without reading them back.
  final _seen = <String, Map<String, String>>{};

  static const _schema = '''
CREATE TABLE IF NOT EXISTS score_docs (
  score_id INTEGER NOT NULL, kind TEXT NOT NULL, json TEXT NOT NULL,
  PRIMARY KEY (score_id, kind));
CREATE TABLE IF NOT EXISTS ink_pages (
  score_id INTEGER NOT NULL, page INTEGER NOT NULL, json TEXT NOT NULL,
  PRIMARY KEY (score_id, page));
CREATE TABLE IF NOT EXISTS doc_entries (
  doc TEXT NOT NULL, key TEXT NOT NULL, json TEXT NOT NULL,
  PRIMARY KEY (doc, key));
CREATE TABLE IF NOT EXISTS docs (
  name TEXT PRIMARY KEY, json TEXT NOT NULL);
''';

  /// Documents kept here whole (but for [_splits]), by their name's first
  /// part.
  static const _perScore = {'marks', 'practice', 'ink'};

  /// Maps kept a row per entry. A document with one keeps its other keys
  /// in its file (null: in [docs], [_inDb]).
  static const _splits = <String, _Split>{
    'midi': (doc: 'midi', key: 'scores'),
    'prefs': (doc: 'prefs', key: 'displayByScore'),
    'logbook': (doc: 'logbook', key: 'days'),
  };

  /// Documents whose other keys are kept here too.
  static const _inDb = {'logbook'};

  /// Whether document [name] is kept here, whole or in part.
  static bool handles(String name) =>
      _splits.containsKey(name) || _scoreDoc(name) != null;

  /// Whether what's left of [name] after [write] goes to its file.
  static bool hasFile(String name) =>
      _splits.containsKey(name) && !_inDb.contains(name);

  static (String kind, int id)? _scoreDoc(String name) {
    final slash = name.indexOf('/');
    if (slash < 0) return null;
    final kind = name.substring(0, slash);
    final id = int.tryParse(name.substring(slash + 1));
    return id != null && _perScore.contains(kind) ? (kind, id) : null;
  }

  /// Document [name]: its rows here, put together with [file] (what its
  /// file holds, for a document kept in part). Null when there's none.
  Map<String, Object?>? read(String name, [Map<String, Object?>? file]) {
    if (_scoreDoc(name) case (final kind, final id)) {
      return kind == 'ink' ? _readInk(id) : _readScoreDoc(id, kind);
    }
    final split = _splits[name]!;
    final rest = _inDb.contains(name) ? _readDoc(name) : file;
    final rows = _db.select('SELECT key, json FROM doc_entries WHERE doc = ?', [
      _entriesName(split),
    ]);
    _seen[_entriesName(split)] = {
      for (final r in rows) r['key'] as String: r['json'] as String,
    };
    if (rows.isEmpty) return rest;
    return {
      ...?rest,
      split.key: {for (final r in rows) r['key'] as String: _decode(r)},
    };
  }

  /// Saves document [name] (only the rows that changed), and returns what
  /// goes to its file ([hasFile]), else null. [changes] gets the rows
  /// that changed: for a score's document (`marks/3`), one keyed by its
  /// id; for a split map (MIDI's scores…), one per entry.
  Map<String, Object?>? write(
    String name,
    Map<String, Object?> json, {
    List<DocChange>? changes,
  }) {
    _db.execute('BEGIN');
    try {
      final out = _write(name, json, changes ?? []);
      _db.execute('COMMIT');
      return out;
    } on Object {
      _db.execute('ROLLBACK');
      _seen.clear();
      rethrow;
    }
  }

  Map<String, Object?>? _write(
    String name,
    Map<String, Object?> json,
    List<DocChange> changes,
  ) {
    if (_scoreDoc(name) case (final kind, final id)) {
      final mine = <DocChange>[];
      if (kind == 'ink') {
        _writeInk(id, json, mine);
      } else {
        _put(
          'score_docs',
          'score_id = ? AND kind = ?',
          [id, kind],
          {'score_id': id, 'kind': kind},
          json,
          mine,
        );
      }
      // One change for the score, whichever of its rows changed.
      if (mine.isNotEmpty) {
        changes.add((
          key: '$id',
          before: mine.length == 1 ? mine.single.before : null,
          after: mine.length == 1 ? mine.single.after : null,
        ));
      }
      return null;
    }
    final split = _splits[name]!;
    final entries = ((json[split.key] as Map?) ?? const {})
        .cast<String, Object?>();
    final rows = {for (final e in entries.entries) e.key: jsonEncode(e.value)};
    _putRows(
      'doc_entries',
      'doc = ?',
      [_entriesName(split)],
      'key',
      rows,
      (key) => {'doc': _entriesName(split), 'key': key},
      changes,
      known: _seen[_entriesName(split)],
    );
    _seen[_entriesName(split)] = rows;
    final rest = {
      for (final e in json.entries)
        if (e.key != split.key) e.key: e.value,
    };
    if (!_inDb.contains(name)) return rest;
    _put('docs', 'name = ?', [name], {'name': name}, rest, []);
    return null;
  }

  /// Deletes document [name]'s rows (and, for one kept in part, every
  /// entry).
  void remove(String name) {
    if (_scoreDoc(name) case (final kind, final id)) {
      if (kind == 'ink') {
        _db.execute('DELETE FROM ink_pages WHERE score_id = ?', [id]);
        _seen.remove(name);
      }
      _db.execute('DELETE FROM score_docs WHERE score_id = ? AND kind = ?', [
        id,
        kind,
      ]);
      return;
    }
    _db.execute('DELETE FROM doc_entries WHERE doc = ?', [
      _entriesName(_splits[name]!),
    ]);
    _seen.remove(_entriesName(_splits[name]!));
    _db.execute('DELETE FROM docs WHERE name = ?', [name]);
  }

  void close() {
    _seen.clear();
    _db.close();
  }

  static String _entriesName(_Split s) => '${s.doc}/${s.key}';

  static Map<String, Object?>? _decode(Row r) =>
      (jsonDecode(r['json'] as String) as Map?)?.cast<String, Object?>();

  Map<String, Object?>? _readScoreDoc(int id, String kind) {
    final rows = _db.select(
      'SELECT json FROM score_docs WHERE score_id = ? AND kind = ?',
      [id, kind],
    );
    return rows.isEmpty ? null : _decode(rows.first);
  }

  Map<String, Object?>? _readDoc(String name) {
    final rows = _db.select('SELECT json FROM docs WHERE name = ?', [name]);
    return rows.isEmpty ? null : _decode(rows.first);
  }

  /// Ink: a row per page (`"3": [...]`), and its other keys as the
  /// `ink` score doc.
  Map<String, Object?>? _readInk(int id) {
    final rest = _readScoreDoc(id, 'ink');
    final pages = _db.select(
      'SELECT page, json FROM ink_pages WHERE score_id = ? ORDER BY page',
      [id],
    );
    _seen['ink/$id'] = {
      for (final r in pages) '${r['page']}': r['json'] as String,
    };
    if (rest == null && pages.isEmpty) return null;
    return {
      ...?rest,
      for (final r in pages) '${r['page']}': jsonDecode(r['json'] as String),
    };
  }

  void _writeInk(int id, Map<String, Object?> json, List<DocChange> changes) {
    final pages = <String, String>{};
    final rest = <String, Object?>{};
    for (final e in json.entries) {
      if (int.tryParse(e.key) != null) {
        pages[e.key] = jsonEncode(e.value);
      } else {
        rest[e.key] = e.value;
      }
    }
    _putRows(
      'ink_pages',
      'score_id = ?',
      [id],
      'page',
      pages,
      (page) => {'score_id': id, 'page': int.parse(page)},
      changes,
      known: _seen['ink/$id'],
    );
    _seen['ink/$id'] = pages;
    _put(
      'score_docs',
      'score_id = ? AND kind = ?',
      [id, 'ink'],
      {'score_id': id, 'kind': 'ink'},
      rest,
      changes,
    );
  }

  /// Writes [json] as the one row of [table] matching [where], unless
  /// it's already there (else adding it to [changes]).
  void _put(
    String table,
    String where,
    List<Object?> args,
    Map<String, Object?> key,
    Map<String, Object?> json,
    List<DocChange> changes,
  ) {
    final text = jsonEncode(json);
    final had = _db.select('SELECT json FROM $table WHERE $where', args);
    final before = had.isEmpty ? null : had.first['json'] as String;
    if (before == text) return;
    _upsert(table, {...key, 'json': text});
    changes.add((key: '', before: before, after: text));
  }

  /// Makes [table]'s rows matching [where] the [rows] given (key column
  /// [keyColumn] → JSON), writing only those that differ and deleting
  /// the others.
  void _putRows(
    String table,
    String where,
    List<Object?> args,
    String keyColumn,
    Map<String, String> rows,
    Map<String, Object?> Function(String key) keyOf,
    List<DocChange> changes, {
    Map<String, String>? known,
  }) {
    final had =
        known ??
        {
          for (final r in _db.select(
            'SELECT $keyColumn AS k, json FROM $table WHERE $where',
            args,
          ))
            '${r['k']}': r['json'] as String,
        };
    for (final e in rows.entries) {
      if (had[e.key] == e.value) continue;
      _upsert(table, {...keyOf(e.key), 'json': e.value});
      changes.add((key: e.key, before: had[e.key], after: e.value));
    }
    for (final k in had.keys) {
      if (rows.containsKey(k)) continue;
      changes.add((key: k, before: had[k], after: null));
      final key = keyOf(k);
      _db.execute(
        'DELETE FROM $table WHERE '
        '${[for (final c in key.keys) '$c = ?'].join(' AND ')}',
        [...key.values],
      );
    }
  }

  void _upsert(String table, Map<String, Object?> row) => _db.execute(
    'INSERT OR REPLACE INTO $table (${row.keys.join(', ')}) '
    'VALUES (${[for (final _ in row.keys) '?'].join(', ')})',
    [...row.values],
  );
}
