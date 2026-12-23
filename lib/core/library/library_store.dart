part of 'library.dart';

/// What [LibraryStore] last wrote, to tell what changed since.
class _Saved {
  Map<int, Score> scores = {};
  Map<int, TrashedScore> trash = {};
  double firstKey = 0;
  double firstTrashKey = 0;
  List<int> scoreOrder = [];
  List<int> trashOrder = [];
  Map<int, double> scoreKeys = {};
  Map<int, double> trashKeys = {};
  Map<String, Setlist> setlists = {};
  Map<String, TrashedSetlist> setlistTrash = {};
  List<String> setlistOrder = [];
  Map<String, double> setlistKeys = {};
  List<MusicLibrary> libraries = [];
  Map<String, Map<String, DateTime>> stones = {};
  String state = '';
}

/// The library as it was when a save began (the library goes on changing
/// while the save is written).
typedef _Taken = ({
  List<Score> scores,
  List<TrashedScore> trash,
  List<Setlist> setlists,
  List<TrashedSetlist> setlistTrash,
  List<MusicLibrary> libraries,
  Map<String, Map<String, DateTime>> stones,
  String state,
});

/// Keeps `library.db` up to date with [Library.shared]: shortly after each
/// change it writes dirty rows in one transaction. Reconciliation is
/// reserved for bulk changes and recovery.
class LibraryStore {
  LibraryStore(this.base);

  final db.LibraryDb base;

  var _saved = _Saved();

  /// The next save rewrites everything (first save, or after a failure).
  var _full = true;
  Library? _owner;

  /// Value ids by category uid, then folded name ([foldValue]).
  final _values = <String, Map<String, int>>{};

  Timer? _timer;
  Library? _pending;
  Future<void> _writing = Future.value();

  /// Goes up with each save begun.
  int _turn = 0;

  /// Saves [l] shortly (changes within 400 ms collapse into one save).
  void schedule(Library l) {
    if (AppStorage.readOnly) return;
    AppStorage.noteChange();
    _pending = l;
    _timer?.cancel();
    _timer = Timer(const Duration(milliseconds: 400), () => unawaited(flush()));
  }

  /// Writes the pending change now, and waits for saves under way.
  Future<void> flush() {
    _timer?.cancel();
    _timer = null;
    final l = _pending;
    _pending = null;
    if (l == null) return _writing;
    final changes = l._changes;
    l._changes = _Changes();
    final incremental = !_full && identical(l, _owner) && !changes.reconcile;
    final taken = incremental ? null : _take(l);
    final state = taken?.state ?? _state(l);
    _owner = l;
    final turn = ++_turn;
    return _writing = _writing.then((_) async {
      try {
        await base.transaction(() {
          if (taken != null) return _save(taken);
          if (_full) return _save(_take(l));
          return _saveChanges(changes, state);
        });
        SaveTrouble.shared.saved(this);
      } on Object catch (e, stack) {
        _full = true;
        // Tried until it works, unless a newer save is queued already:
        // that one writes everything.
        if (turn == _turn) _pending ??= l;
        SaveTrouble.shared.failed(this, 'saving the library', e, stack, flush);
      }
    });
  }

  /// The [db.LibraryState] row each save rewrites.
  static const _savedKey = 'saved';

  /// Drops the pending save and closes the database.
  Future<void> close() async {
    _timer?.cancel();
    await _writing;
    _pending = null;
    SaveTrouble.shared.saved(this);
    await base.close();
  }

  static _Taken _take(Library l) => (
    scores: l._scores,
    trash: [...l._trash],
    setlists: [...l._setlists],
    setlistTrash: [...l._setlistTrash],
    libraries: [...l._libraries],
    stones: {
      'scores': {...l._goneScores},
      'setlists': {...l._goneSetlists},
      'libraries': {...l._goneLibraries},
    },
    state: _state(l),
  );

  static String _state(Library l) => jsonEncode({
    'current': l._current,
    'recents': l._recents,
    'active': l.activeSetlistId,
    'position': l.activePosition,
    'last': l.lastSetlistId,
    'lastPosition': l.lastPosition,
    // When sync brought what's in the Trash there, by uid.
    'arrived': {
      for (final t in l._trash) t.score.uid: ?_date(t.arrivedAt),
      for (final t in l._setlistTrash) t.setlist.uid: ?_date(t.arrivedAt),
    },
    'recovered': _stonesJson(l.recoveredSetlists),
  });

  Future<void> _save(_Taken t) async {
    final full = _full;
    if (full) await _wipe();
    final was = _saved;
    final now = _Saved();
    final librariesChanged = !_sameOrder(
      t.libraries,
      full ? const <MusicLibrary>[] : was.libraries,
    );

    // Scores and the Trash: rows that changed, keys that moved.
    now.scoreOrder = [for (final s in t.scores) s.id];
    now.trashOrder = [for (final x in t.trash) x.score.id];
    now.scoreKeys = _sameOrder(now.scoreOrder, was.scoreOrder)
        ? was.scoreKeys
        : sortKeys(now.scoreOrder, was.scoreKeys);
    now.trashKeys = _sameOrder(now.trashOrder, was.trashOrder)
        ? was.trashKeys
        : sortKeys(now.trashOrder, was.trashKeys);
    final gone = {...was.scores.keys, ...was.trash.keys}
      ..removeAll(now.scoreOrder)
      ..removeAll(now.trashOrder);
    final rekeys = <int, double>{};
    final puts = <_Put>[];
    for (final s in t.scores) {
      now.scores[s.id] = s;
      final old = was.scores[s.id];
      final key = now.scoreKeys[s.id]!;
      if (identical(old, s)) {
        if (was.scoreKeys[s.id] != key) rekeys[s.id] = key;
        continue;
      }
      puts.add((s, key, null, old ?? was.trash[s.id]?.score));
    }
    for (final x in t.trash) {
      final id = x.score.id;
      now.trash[id] = x;
      final old = was.trash[id];
      final key = now.trashKeys[id]!;
      if (old != null &&
          identical(old.score, x.score) &&
          old.deletedAt == x.deletedAt) {
        if (was.trashKeys[id] != key) rekeys[id] = key;
        continue;
      }
      puts.add((x.score, key, x.deletedAt, old?.score ?? was.scores[id]));
    }

    // Setlists.
    now.setlistOrder = [for (final l in t.setlists) l.id];
    now.setlistKeys = _sameOrder(now.setlistOrder, was.setlistOrder)
        ? was.setlistKeys
        : sortKeys(now.setlistOrder, was.setlistKeys);
    now.setlists = {for (final l in t.setlists) l.id: l};
    now.setlistTrash = {for (final x in t.setlistTrash) x.setlist.id: x};
    final goneLists = {...was.setlists.keys, ...was.setlistTrash.keys}
      ..removeAll(now.setlists.keys)
      ..removeAll(now.setlistTrash.keys);

    // Every value the rows below point to gets its id first.
    await _ensureValues([
      for (final (s, _, _, old) in puts)
        if (!_sameTags(old, s)) ..._valuesOf(s),
      if (librariesChanged)
        for (final l in t.libraries)
          for (final c in l.categories)
            for (final v in c.values) (c.uid, v),
    ]);
    await _respellValues(puts, gone);

    await base.batch((b) {
      if (librariesChanged) _saveLibraries(b, t.libraries);
      for (final ids in _chunks(gone)) {
        b.deleteWhere(base.scores, (r) => r.id.isIn(ids));
      }
      SearchDb.dropScoreSearch(b, gone);
      for (final MapEntry(key: id, value: key) in rekeys.entries) {
        b.update(
          base.scores,
          db.ScoresCompanion(sortKey: drift.Value(key)),
          where: (r) => r.id.equals(id),
        );
      }
      _putScores(b, puts);
      for (final ids in _chunks(goneLists)) {
        b.deleteWhere(base.setlists, (r) => r.id.isIn(ids));
      }
      for (final l in t.setlists) {
        final key = now.setlistKeys[l.id]!;
        final old = was.setlists[l.id];
        if (identical(old, l)) {
          if (was.setlistKeys[l.id] != key) {
            b.update(
              base.setlists,
              db.SetlistsCompanion(sortKey: drift.Value(key)),
              where: (r) => r.id.equals(l.id),
            );
          }
          continue;
        }
        _putSetlist(b, l, key, old);
      }
      for (final (i, x) in t.setlistTrash.indexed) {
        final l = x.setlist;
        final old = was.setlistTrash[l.id];
        if (identical(old?.setlist, l) && old?.deletedAt == x.deletedAt) {
          continue;
        }
        // Read back by date; the key orders those deleted together.
        _putSetlist(b, l, i.toDouble(), null, trashedAt: x.deletedAt);
      }
      _saveStones(b, t.stones, full ? const {} : was.stones);
      // Tells score windows the library changed (not just a document or
      // the text index, which share the file).
      b.insert(
        base.libraryState,
        db.LibraryStateCompanion.insert(
          key: _savedKey,
          value: '${DateTime.now().microsecondsSinceEpoch}',
        ),
        mode: drift.InsertMode.insertOrReplace,
      );
      if (t.state != was.state || full) {
        b.insert(
          base.libraryState,
          db.LibraryStateCompanion.insert(key: 'state', value: t.state),
          mode: drift.InsertMode.insertOrReplace,
        );
      }
    });
    now
      ..libraries = t.libraries
      ..stones = t.stones
      ..state = t.state;
    // Values can only fall out of use when tags, categories or scores go.
    if (full ||
        librariesChanged ||
        gone.isNotEmpty ||
        puts.any((p) => !_sameTags(p.$4, p.$1))) {
      await _dropUnusedValues();
    }
    now.firstTrashKey = now.trashKeys[now.trashOrder.firstOrNull] ?? 0;
    now.firstKey = now.scoreKeys[now.scoreOrder.firstOrNull] ?? 0;
    _saved = now;
    _full = false;
  }

  /// Empties every table, for a full save.
  Future<void> _wipe() async {
    await base.batch((b) {
      for (final table in base.allTables) {
        b.deleteWhere(table, (_) => const drift.Constant(true));
      }
      b.customStatement('DELETE FROM score_search');
    });
    _values.clear();
    _saved = _Saved();
  }

  /// Adds to [b] each changed score's row, and its libraries and values
  /// where they differ from the version last saved.
  void _putScores(drift.Batch b, List<_Put> puts) {
    b.insertAllOnConflictUpdate(base.scores, [
      for (final (s, key, trashedAt, _) in puts) _scoreRow(s, key, trashedAt),
    ]);
    final relink = [
      for (final (s, _, _, old) in puts)
        if (old == null || !_sameOrder(old.libraries, s.libraries)) s,
    ];
    for (final ids in _chunks(relink.map((s) => s.id))) {
      b.deleteWhere(base.scoreLibraries, (r) => r.scoreId.isIn(ids));
    }
    b.insertAll(base.scoreLibraries, [
      for (final s in relink)
        for (final (i, uid) in s.libraries.indexed)
          db.ScoreLibrariesCompanion.insert(
            scoreId: s.id,
            libraryUid: uid,
            position: i,
          ),
    ]);
    final retag = [
      for (final (s, _, _, old) in puts)
        if (!_sameTags(old, s)) s,
    ];
    for (final ids in _chunks(retag.map((s) => s.id))) {
      b.deleteWhere(base.scoreValues, (r) => r.scoreId.isIn(ids));
    }
    final rows = <db.ScoreValuesCompanion>[];
    for (final s in retag) {
      final seen = <int>{};
      for (final (i, (category, name)) in _valuesOf(s).indexed) {
        final id = _values[category]![foldValue(name)]!;
        if (seen.add(id)) {
          rows.add(
            db.ScoreValuesCompanion.insert(
              scoreId: s.id,
              valueId: id,
              position: i,
            ),
          );
        }
      }
    }
    b.insertAll(base.scoreValues, rows);
    for (final (s, _, _, old) in puts) {
      if (old == null || _searchText(old) != _searchText(s)) _index(b, s);
    }
  }

  static bool _sameTags(Score? old, Score s) =>
      old != null &&
      _sameOrder(old.tags, s.tags) &&
      _sameValues(old.categories, s.categories);

  /// [s]'s tags and category values, as (category uid, name).
  static List<(String, String)> _valuesOf(Score s) => [
    for (final t in s.tags) (db.tagsCategory, t),
    for (final e in s.categories.entries)
      for (final v in e.value) (e.key, v),
  ];

  /// What [score_search] holds for [s], to tell whether it changed.
  static String _searchText(Score s) =>
      [s.title, s.composer, s.era, ..._tagsOf(s)].join('\n');

  static List<String> _tagsOf(Score s) => [
    ...s.tags,
    for (final vs in s.categories.values) ...vs,
  ];

  void _index(drift.Batch b, Score s) => SearchDb.putScoreSearch(
    b,
    s.id,
    title: s.title,
    composer: s.composer,
    era: s.era,
    tags: _tagsOf(s),
  );

  /// Gives every value in [values] an id, adding the new ones (not listed).
  Future<void> _ensureValues(List<(String, String)> values) async {
    final missing = <(String, String), String>{};
    for (final (category, name) in values) {
      final key = foldValue(name);
      if (_values[category]?[key] == null) missing[(category, key)] ??= name;
    }
    if (missing.isEmpty) return;
    await base.batch(
      (b) => b.insertAll(base.categoryValues, [
        for (final MapEntry(key: (category, key), value: name)
            in missing.entries)
          db.CategoryValuesCompanion.insert(
            uid: newUid(),
            categoryUid: category,
            name: name,
            nameKey: key,
          ),
      ], mode: drift.InsertMode.insertOrIgnore),
    );
    final categories = {for (final (c, _) in missing.keys) c};
    for (final v in await (base.select(
      base.categoryValues,
    )..where((r) => r.categoryUid.isIn(categories))).get()) {
      (_values[v.categoryUid] ??= {})[v.nameKey] = v.id;
    }
  }

  /// Adds to [b]: rewrite the libraries and their categories (a few rows,
  /// so all of them).
  void _saveLibraries(drift.Batch b, List<MusicLibrary> now) {
    b
      ..deleteWhere(base.musicLibraries, (_) => const drift.Constant(true))
      ..deleteWhere(base.categories, (r) => r.uid.equals(db.tagsCategory).not())
      ..insertAll(base.musicLibraries, [
        for (final (i, l) in now.indexed)
          db.MusicLibrariesCompanion.insert(
            uid: l.uid,
            name: l.name,
            updatedAt: drift.Value(_date(l.updatedAt)),
            position: i,
            folders: drift.Value(
              l.folders.isEmpty ? '{}' : jsonEncode(l.folders.toJson()),
            ),
          ),
      ])
      // Every value leaves its list, then the listed ones take their place.
      ..update(
        base.categoryValues,
        const db.CategoryValuesCompanion(position: drift.Value(null)),
        where: (r) => r.categoryUid.equals(db.tagsCategory).not(),
      );
    for (final l in now) {
      for (final (i, c) in l.categories.indexed) {
        b.insert(
          base.categories,
          db.CategoriesCompanion.insert(
            uid: c.uid,
            libraryUid: l.uid,
            name: c.name,
            color: drift.Value(c.color),
            single: drift.Value(c.single),
            position: i,
          ),
        );
        for (final (j, v) in c.values.indexed) {
          final id = _values[c.uid]![foldValue(v)]!;
          b.update(
            base.categoryValues,
            db.CategoryValuesCompanion(
              name: drift.Value(v),
              position: drift.Value(j),
            ),
            where: (r) => r.id.equals(id),
          );
        }
      }
    }
  }

  void _saveStones(
    drift.Batch b,
    Map<String, Map<String, DateTime>> now,
    Map<String, Map<String, DateTime>> was,
  ) {
    for (final MapEntry(key: kind, value: stones) in now.entries) {
      final old = was[kind] ?? const {};
      final dropped = [
        for (final uid in old.keys)
          if (!stones.containsKey(uid)) uid,
      ];
      for (final uids in _chunks(dropped)) {
        b.deleteWhere(
          base.tombstones,
          (r) => r.kind.equals(kind) & r.uid.isIn(uids),
        );
      }
      b.insertAllOnConflictUpdate(base.tombstones, [
        for (final MapEntry(key: uid, value: at) in stones.entries)
          if (old[uid] != at)
            db.TombstonesCompanion.insert(
              kind: kind,
              uid: uid,
              at: at.toIso8601String(),
            ),
      ]);
    }
  }
}

/// A score row to write: the score, its sort key, when it went to the
/// Trash (null if it's not there), and the version last saved.
typedef _Put = (Score, double, DateTime?, Score?);

/// [ids] in chunks small enough for one statement's parameters.
Iterable<List<T>> _chunks<T>(Iterable<T> ids) sync* {
  final all = ids.toList();
  for (var i = 0; i < all.length; i += 500) {
    yield all.sublist(i, i + 500 > all.length ? all.length : i + 500);
  }
}

bool _sameOrder<T>(List<T> a, List<T> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (!identical(a[i], b[i]) && a[i] != b[i]) return false;
  }
  return true;
}

bool _sameValues(Map<String, List<String>> a, Map<String, List<String>> b) =>
    a.length == b.length &&
    a.entries.every((e) => b[e.key] != null && _sameOrder(e.value, b[e.key]!));
