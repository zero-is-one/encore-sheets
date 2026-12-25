import 'dart:convert';

import 'package:sqlite3/sqlite3.dart';

part 'written_text.dart';

/// A map inside a document whose entries are kept as rows of their own:
/// document [doc]'s key [key].
typedef _Split = ({String doc, String key});

/// A row a save changed: for a score's document its id, for a map kept a
/// row per entry ([DocsDb]) the entry's key; and its JSON before and
/// after (null: none).
typedef DocChange = ({String key, String? before, String? after});

/// One SQL statement a save runs, and its arguments.
typedef DocStatement = (String sql, List<Object?> args);

/// What saving a document takes: the [statements] to run (in one
/// transaction), the rows they change, and what goes to the document's
/// file ([DocsDb.hasFile]; null: nothing).
typedef DocsPlan = ({
  List<DocStatement> statements,
  List<DocChange> changes,
  Map<String, Object?>? file,
});

/// The documents kept in the library's database (`library.db`) instead of
/// JSON files, read and written through `AppStorage` like the others:
///
/// - `marks/<id>` and `practice/<id>`: a row per score (`score_docs`);
/// - `ink/<id>`: a row per page (`ink_pages`), so a stroke rewrites its
///   page only, and the score's own layers (a row in `score_docs`);
/// - the `scores` of `midi` and the `displayByScore` of `prefs`: a row
///   per score (`doc_entries`); the rest of those stays in their files;
/// - `logbook`: a row per day, and one for the rest;
/// - `sync_items`: a row per score, setlist, library and paper, with when
///   each small part of it changed, for sync. It's here so it always goes
///   with the library it's about, into backups and back (`ItemRecord`);
/// - `sync_removals`: a row per setlist, with what was taken out of it
///   since the last sync.
///
/// Reads are synchronous, on this isolate: a few small rows by key (WAL
/// lets them read while another connection writes). A save is planned
/// here ([plan], [planParts]: only the rows whose JSON changed) and its
/// statements run elsewhere (`AppStorage` hands them to the library's
/// background connection), or here with [apply] when there's none.
class DocsDb {
  DocsDb._(this._db);

  /// Opens the database at [path] (creating its tables unless
  /// [readOnly]).
  factory DocsDb.open(String path, {bool readOnly = false}) {
    final db = sqlite3.open(path);
    try {
      db
        ..execute('PRAGMA busy_timeout = 5000')
        ..execute('PRAGMA journal_mode = WAL')
        ..execute('PRAGMA synchronous = NORMAL')
        // Checkpoints are left to the library's background connection, so
        // a commit here never copies the log on the UI thread.
        ..execute('PRAGMA wal_autocheckpoint = 0')
        ..execute(readOnly ? 'PRAGMA query_only = ON' : _schema);
    } on Object {
      // A damaged file: let go of it, so it can be moved out of the way.
      db.close();
      rethrow;
    }
    return DocsDb._(db);
  }

  final Database _db;

  /// Rows as last read or planned (key → JSON), by what they belong to
  /// (`ink/<id>`'s pages, a split map's entries, a whole document under
  /// its name), so a save compares without reading them back.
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
  static const _perScore = {'marks', 'practice', 'ink', 'pages'};

  /// Maps kept a row per entry. A document with one keeps its other keys
  /// in its file (null: in [docs], [_inDb]).
  static const _splits = <String, _Split>{
    'midi': (doc: 'midi', key: 'scores'),
    'prefs': (doc: 'prefs', key: 'displayByScore'),
    'logbook': (doc: 'logbook', key: 'days'),
    'sync_items': (doc: 'sync_items', key: 'items'),
    'sync_removals': (doc: 'sync_removals', key: 'lists'),
  };

  /// Documents whose other keys are kept here too.
  static const _inDb = {'logbook', 'sync_items', 'sync_removals'};

  /// Whether document [name] is kept here, whole or in part.
  static bool handles(String name) =>
      _splits.containsKey(name) || _scoreDoc(name) != null;

  /// Whether what's left of [name] after [write] goes to its file.
  static bool hasFile(String name) =>
      _splits.containsKey(name) && !_inDb.contains(name);

  /// Whether [planParts] can save [name] a row at a time: ink by page,
  /// a split map by entry.
  static bool savesParts(String name) =>
      _splits.containsKey(name) || _scoreDoc(name)?.$1 == 'ink';

  static (String kind, int id)? _scoreDoc(String name) {
    final slash = name.indexOf('/');
    if (slash < 0) return null;
    final kind = name.substring(0, slash);
    final id = int.tryParse(name.substring(slash + 1));
    return id != null && _perScore.contains(kind) ? (kind, id) : null;
  }

  // ── Reading ──────────────────────────────────────────────────────────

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

  /// Page [page] of `ink/<id>` alone (a cover needs no other), or null.
  List<Object?>? readInkPage(int id, int page) {
    final known = _seen['ink/$id'];
    final text = known != null
        ? known['$page']
        : _db.select(
                'SELECT json FROM ink_pages WHERE score_id = ? AND page = ?',
                [id, page],
              ).firstOrNull?['json']
              as String?;
    return text == null ? null : jsonDecode(text) as List<Object?>?;
  }

  /// The layers kept with `ink/<id>`, without its pages; null when it has
  /// none.
  List<Object?>? readInkLayers(int id) =>
      _readScoreDoc(id, 'ink')?['layers'] as List<Object?>?;

  /// Ids of the scores whose marks hold [text] in quotes.
  List<int> scoresWithMarks(String text) => [
    for (final r in _db.select(
      "SELECT score_id FROM score_docs WHERE kind = 'marks' "
      'AND instr(json, ?) > 0',
      ['"$text"'],
    ))
      r['score_id'] as int,
  ];

  /// Ids of the scores with ink that may be on layer [layer] (a text that
  /// looks like an item's layer counts too).
  List<int> scoresWithInkOn(int layer) => [
    for (final r in _db.select(
      'SELECT DISTINCT score_id FROM ink_pages '
      'WHERE instr(json, ?) > 0 OR instr(json, ?) > 0',
      ['"l":$layer,', '"l":$layer}'],
    ))
      r['score_id'] as int,
  ];

  static Map<String, Object?>? _decode(Row r) =>
      (jsonDecode(r['json'] as String) as Map?)?.cast<String, Object?>();

  Map<String, Object?>? _readScoreDoc(int id, String kind) {
    final rows = _db.select(
      'SELECT json FROM score_docs WHERE score_id = ? AND kind = ?',
      [id, kind],
    );
    final text = rows.firstOrNull?['json'] as String?;
    _seen[kind == 'ink' ? 'ink/$id#rest' : '$kind/$id'] = {'': ?text};
    return text == null ? null : _decode(rows.first);
  }

  Map<String, Object?>? _readDoc(String name) {
    final rows = _db.select('SELECT json FROM docs WHERE name = ?', [name]);
    final text = rows.firstOrNull?['json'] as String?;
    _seen['docs/$name'] = {'': ?text};
    return text == null ? null : _decode(rows.first);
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

  // ── Planning saves ───────────────────────────────────────────────────

  /// Plans saving document [name] whole: only the rows that changed.
  DocsPlan plan(String name, Map<String, Object?> json) {
    final out = _Plan();
    if (_scoreDoc(name) case (final kind, final id)) {
      final mine = <DocChange>[];
      if (kind == 'ink') {
        _planInk(out, id, json, mine);
      } else {
        _planOne(
          out,
          'score_docs',
          '$kind/$id',
          {'score_id': id, 'kind': kind},
          json,
          mine,
        );
      }
      _oneChange(out, id, mine);
      return out.done();
    }
    final split = _splits[name]!;
    final entries = ((json[split.key] as Map?) ?? const {})
        .cast<String, Object?>();
    final rows = {for (final e in entries.entries) e.key: jsonEncode(e.value)};
    _planRows(
      out,
      'doc_entries',
      _entriesName(split),
      rows,
      (key) => {'doc': _entriesName(split), 'key': key},
      whole: true,
    );
    final rest = {
      for (final e in json.entries)
        if (e.key != split.key) e.key: e.value,
    };
    if (!_inDb.contains(name)) return out.done(file: rest);
    _planOne(out, 'docs', 'docs/$name', {'name': name}, rest, []);
    return out.done();
  }

  /// Plans saving only [parts] of document [name] ([savesParts]): pages
  /// of ink (`"3"`), entries of a split map; null deletes one. The rest
  /// of the document is left as it is.
  DocsPlan planParts(String name, Map<String, Object?> parts) {
    final out = _Plan();
    final rows = {
      for (final e in parts.entries)
        e.key: e.value == null ? null : jsonEncode(e.value),
    };
    if (_scoreDoc(name) case ('ink', final id)) {
      final mine = <DocChange>[];
      _planRows(
        out,
        'ink_pages',
        'ink/$id',
        rows,
        (page) => {'score_id': id, 'page': int.parse(page)},
        changes: mine,
      );
      _oneChange(out, id, mine);
      return out.done();
    }
    final split = _splits[name]!;
    _planRows(
      out,
      'doc_entries',
      _entriesName(split),
      rows,
      (key) => {'doc': _entriesName(split), 'key': key},
    );
    return out.done();
  }

  /// Plans deleting document [name]'s rows (and, for one kept in part,
  /// every entry).
  List<DocStatement> planRemove(String name) {
    if (_scoreDoc(name) case (final kind, final id)) {
      _seen
        ..remove(name)
        ..remove('$name#rest');
      return [
        if (kind == 'ink')
          ('DELETE FROM ink_pages WHERE score_id = ?', <Object?>[id]),
        (
          'DELETE FROM score_docs WHERE score_id = ? AND kind = ?',
          <Object?>[id, kind],
        ),
      ];
    }
    final entries = _entriesName(_splits[name]!);
    _seen
      ..remove(entries)
      ..remove('docs/$name');
    return [
      ('DELETE FROM doc_entries WHERE doc = ?', <Object?>[entries]),
      ('DELETE FROM docs WHERE name = ?', <Object?>[name]),
    ];
  }

  /// Runs [statements] here, in one transaction (when there's no
  /// background connection to run them).
  void apply(List<DocStatement> statements) {
    if (statements.isEmpty) return;
    _db.execute('BEGIN');
    try {
      for (final (sql, args) in statements) {
        _db.execute(sql, args);
      }
      _db.execute('COMMIT');
    } on Object {
      forget();
      // A full disk has rolled it back already: asking again would throw,
      // and hide why.
      if (!_db.autocommit) _db.execute('ROLLBACK');
      rethrow;
    }
  }

  /// Forgets what was planned (a save failed: compare with the disk next
  /// time).
  void forget() => _seen.clear();

  /// Saves document [name] here at once (see [plan]), and returns what
  /// goes to its file ([hasFile]), else null. [changes] gets the rows
  /// that changed.
  Map<String, Object?>? write(
    String name,
    Map<String, Object?> json, {
    List<DocChange>? changes,
  }) {
    final p = plan(name, json);
    apply(p.statements);
    changes?.addAll(p.changes);
    return p.file;
  }

  /// Deletes document [name]'s rows here at once.
  void remove(String name) => apply(planRemove(name));

  void close() {
    _seen.clear();
    _db.close();
  }

  static String _entriesName(_Split s) => '${s.doc}/${s.key}';

  /// One change for score [id], whichever of its rows changed.
  static void _oneChange(_Plan out, int id, List<DocChange> mine) {
    if (mine.isEmpty) return;
    out.changes.add((
      key: '$id',
      before: mine.length == 1 ? mine.single.before : null,
      after: mine.length == 1 ? mine.single.after : null,
    ));
  }

  void _planInk(
    _Plan out,
    int id,
    Map<String, Object?> json,
    List<DocChange> changes,
  ) {
    final pages = <String, String?>{};
    final rest = <String, Object?>{};
    for (final e in json.entries) {
      if (int.tryParse(e.key) != null) {
        pages[e.key] = jsonEncode(e.value);
      } else {
        rest[e.key] = e.value;
      }
    }
    _planRows(
      out,
      'ink_pages',
      'ink/$id',
      pages,
      (page) => {'score_id': id, 'page': int.parse(page)},
      changes: changes,
      whole: true,
    );
    _planOne(
      out,
      'score_docs',
      'ink/$id#rest',
      {'score_id': id, 'kind': 'ink'},
      rest,
      changes,
    );
  }

  /// Plans writing [json] as the one row of [table] keyed [key], unless
  /// it's already there (else adding it to [changes]). [seen] names it
  /// in [_seen].
  void _planOne(
    _Plan out,
    String table,
    String seen,
    Map<String, Object?> key,
    Map<String, Object?> json,
    List<DocChange> changes,
  ) {
    final text = jsonEncode(json);
    final known = _seen[seen];
    final before = known != null
        ? known['']
        : _db.select('SELECT json FROM $table WHERE ${_where(key)}', [
                ...key.values,
              ]).firstOrNull?['json']
              as String?;
    _seen[seen] = {'': text};
    if (before == text) return;
    out.statements.add(_upsert(table, {...key, 'json': text}));
    changes.add((key: '', before: before, after: text));
  }

  /// Plans making the rows of [table] that belong to [seen] hold [rows]
  /// (key → JSON, null: none), writing only those that differ. With
  /// [whole], [rows] is all of them: the others are deleted.
  void _planRows(
    _Plan out,
    String table,
    String seen,
    Map<String, String?> rows,
    Map<String, Object?> Function(String key) keyOf, {
    List<DocChange>? changes,
    bool whole = false,
  }) {
    final known = _seen[seen];
    String? had(String k) {
      if (known != null) return known[k];
      final key = keyOf(k);
      return _db.select('SELECT json FROM $table WHERE ${_where(key)}', [
            ...key.values,
          ]).firstOrNull?['json']
          as String?;
    }

    // Every row, to know what to delete: known, else read.
    final all = whole && known == null ? _readAll(table, seen, keyOf) : known;
    final changed = changes ?? out.changes;
    for (final MapEntry(key: k, value: text) in rows.entries) {
      final before = all != null ? all[k] : had(k);
      if (before == text) continue;
      out.statements.add(
        text == null
            ? _delete(table, keyOf(k))
            : _upsert(table, {...keyOf(k), 'json': text}),
      );
      changed.add((key: k, before: before, after: text));
    }
    if (whole && all != null) {
      for (final k in all.keys) {
        if (rows.containsKey(k)) continue;
        out.statements.add(_delete(table, keyOf(k)));
        changed.add((key: k, before: all[k], after: null));
      }
    }
    if (whole) {
      _seen[seen] = {
        for (final e in rows.entries)
          if (e.value != null) e.key: e.value!,
      };
    } else if (known != null) {
      for (final MapEntry(key: k, value: text) in rows.entries) {
        if (text == null) {
          known.remove(k);
        } else {
          known[k] = text;
        }
      }
    }
  }

  /// The rows of [table] belonging to [seen] (the key columns [keyOf]
  /// gives, but for the last, pick them).
  Map<String, String> _readAll(
    String table,
    String seen,
    Map<String, Object?> Function(String key) keyOf,
  ) {
    final key = keyOf('0');
    final cols = key.keys.toList();
    final owner = cols.sublist(0, cols.length - 1);
    return {
      for (final r in _db.select(
        'SELECT ${cols.last} AS k, json FROM $table WHERE '
        '${[for (final c in owner) '$c = ?'].join(' AND ')}',
        [for (final c in owner) key[c]],
      ))
        '${r['k']}': r['json'] as String,
    };
  }

  static String _where(Map<String, Object?> key) =>
      [for (final c in key.keys) '$c = ?'].join(' AND ');

  static DocStatement _delete(String table, Map<String, Object?> key) =>
      ('DELETE FROM $table WHERE ${_where(key)}', [...key.values]);

  static DocStatement _upsert(String table, Map<String, Object?> row) => (
    'INSERT OR REPLACE INTO $table (${row.keys.join(', ')}) '
        'VALUES (${[for (final _ in row.keys) '?'].join(', ')})',
    [...row.values],
  );
}

/// A save being planned.
class _Plan {
  final statements = <DocStatement>[];
  final changes = <DocChange>[];

  DocsPlan done({Map<String, Object?>? file}) =>
      (statements: statements, changes: changes, file: file);
}
