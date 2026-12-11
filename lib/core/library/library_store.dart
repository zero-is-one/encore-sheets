part of 'library.dart';

/// What [LibraryStore] last wrote, to tell what changed since.
class _Saved {
  Map<int, Score> scores = {};
  Map<int, TrashedScore> trash = {};
  List<int> scoreOrder = [];
  List<int> trashOrder = [];
  Map<int, double> scoreKeys = {};
  Map<int, double> trashKeys = {};
  Map<String, Setlist> setlists = {};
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
  List<MusicLibrary> libraries,
  Map<String, Map<String, DateTime>> stones,
  String state,
});

/// Keeps `library.db` up to date with [Library.shared]: shortly after each
/// change it writes only the rows that changed, in one transaction, so a
/// save costs the same however big the library is.
class LibraryStore {
  LibraryStore(this.base);

  final db.LibraryDb base;

  var _saved = _Saved();

  /// The next save rewrites everything (first save, or after a failure).
  var _full = true;

  /// Value ids by category uid, then folded name ([foldValue]).
  final _values = <String, Map<String, int>>{};

  Timer? _timer;
  Library? _pending;
  Future<void> _writing = Future.value();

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
    final taken = _take(l);
    return _writing = _writing.then((_) async {
      try {
        await base.transaction(() => _save(taken));
      } on Object catch (e) {
        debugPrint('Could not save the library: $e');
        _full = true;
        // Tried again with the next change.
        _pending ??= l;
      }
    });
  }

  /// Drops the pending save and closes the database.
  Future<void> close() async {
    _timer?.cancel();
    _pending = null;
    await _writing;
    await base.close();
  }

  static _Taken _take(Library l) => (
    scores: [...l._scores],
    trash: [...l._trash],
    setlists: [...l._setlists],
    libraries: [...l._libraries],
    stones: {
      'scores': {...l._goneScores},
      'setlists': {...l._goneSetlists},
      'libraries': {...l._goneLibraries},
    },
    state: jsonEncode({
      'current': l._current,
      'recents': l._recents,
      'active': l.activeSetlistId,
      'position': l.activePosition,
    }),
  );

  Future<void> _save(_Taken t) async {
    final full = _full;
    if (full) await _wipe();
    final was = _saved;
    final now = _Saved();
    await _saveLibraries(t.libraries, full ? const [] : was.libraries);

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
    if (gone.isNotEmpty) {
      await (base.delete(base.scores)..where((r) => r.id.isIn(gone))).go();
      await base.dropScoreSearch(gone);
    }
    for (final s in t.scores) {
      now.scores[s.id] = s;
      final old = was.scores[s.id];
      final key = now.scoreKeys[s.id]!;
      if (identical(old, s)) {
        if (was.scoreKeys[s.id] != key) await _rekey(s.id, key);
        continue;
      }
      await _putScore(s, key, null, old ?? was.trash[s.id]?.score);
    }
    for (final x in t.trash) {
      final id = x.score.id;
      now.trash[id] = x;
      final old = was.trash[id];
      final key = now.trashKeys[id]!;
      if (old != null &&
          identical(old.score, x.score) &&
          old.deletedAt == x.deletedAt) {
        if (was.trashKeys[id] != key) await _rekey(id, key);
        continue;
      }
      await _putScore(x.score, key, x.deletedAt, old?.score ?? was.scores[id]);
    }

    // Setlists.
    now.setlistOrder = [for (final l in t.setlists) l.id];
    now.setlistKeys = _sameOrder(now.setlistOrder, was.setlistOrder)
        ? was.setlistKeys
        : sortKeys(now.setlistOrder, was.setlistKeys);
    final goneLists = {...was.setlists.keys}..removeAll(now.setlistOrder);
    if (goneLists.isNotEmpty) {
      await (base.delete(
        base.setlists,
      )..where((r) => r.id.isIn(goneLists))).go();
    }
    for (final l in t.setlists) {
      now.setlists[l.id] = l;
      final key = now.setlistKeys[l.id]!;
      final old = was.setlists[l.id];
      if (identical(old, l)) {
        if (was.setlistKeys[l.id] != key) {
          await (base.update(base.setlists)..where((r) => r.id.equals(l.id)))
              .write(db.SetlistsCompanion(sortKey: drift.Value(key)));
        }
        continue;
      }
      await base
          .into(base.setlists)
          .insertOnConflictUpdate(_setlistRow(l, key));
      if (old == null || !_sameOrder(old.scoreIds, l.scoreIds)) {
        await (base.delete(
          base.setlistEntries,
        )..where((r) => r.setlistId.equals(l.id))).go();
        await base.batch(
          (b) => b.insertAll(base.setlistEntries, [
            for (final (i, id) in l.scoreIds.indexed)
              db.SetlistEntriesCompanion.insert(
                setlistId: l.id,
                position: i,
                scoreId: id,
              ),
          ]),
        );
      }
    }

    await _saveStones(t.stones, full ? const {} : was.stones);
    now
      ..libraries = t.libraries
      ..stones = t.stones
      ..state = t.state;
    if (t.state != was.state || full) {
      await base
          .into(base.libraryState)
          .insertOnConflictUpdate(
            db.LibraryStateCompanion.insert(key: 'state', value: t.state),
          );
    }
    await _dropUnusedValues();
    _saved = now;
    _full = false;
  }

  /// Empties every table, for a full save.
  Future<void> _wipe() async {
    for (final table in base.allTables) {
      await base.delete(table).go();
    }
    await base.customStatement('DELETE FROM score_search');
    _values.clear();
    _saved = _Saved();
  }

  Future<void> _rekey(int id, double key) =>
      (base.update(base.scores)..where((r) => r.id.equals(id))).write(
        db.ScoresCompanion(sortKey: drift.Value(key)),
      );

  /// Writes [s]'s row, and its libraries and values when they differ from
  /// [old]'s (the version last saved, if any).
  Future<void> _putScore(
    Score s,
    double key,
    DateTime? trashedAt,
    Score? old,
  ) async {
    await base
        .into(base.scores)
        .insertOnConflictUpdate(_scoreRow(s, key, trashedAt));
    if (old == null || _searchText(old) != _searchText(s)) {
      await _index(s);
    }
    if (old == null || !_sameOrder(old.libraries, s.libraries)) {
      await (base.delete(
        base.scoreLibraries,
      )..where((r) => r.scoreId.equals(s.id))).go();
      await base.batch(
        (b) => b.insertAll(base.scoreLibraries, [
          for (final (i, uid) in s.libraries.indexed)
            db.ScoreLibrariesCompanion.insert(
              scoreId: s.id,
              libraryUid: uid,
              position: i,
            ),
        ]),
      );
    }
    if (old != null &&
        _sameOrder(old.tags, s.tags) &&
        _sameValues(old.categories, s.categories)) {
      return;
    }
    await (base.delete(
      base.scoreValues,
    )..where((r) => r.scoreId.equals(s.id))).go();
    final rows = <db.ScoreValuesCompanion>[];
    final seen = <int>{};
    for (final (category, values) in [
      (db.tagsCategory, s.tags),
      for (final e in s.categories.entries) (e.key, e.value),
    ]) {
      for (final (i, name) in values.indexed) {
        final id = await _valueId(category, name);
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
    await base.batch((b) => b.insertAll(base.scoreValues, rows));
  }

  /// What [score_search] holds for [s], to tell whether it changed.
  static String _searchText(Score s) =>
      [s.title, s.composer, s.era, ..._tagsOf(s)].join('\n');

  static List<String> _tagsOf(Score s) => [
    ...s.tags,
    for (final vs in s.categories.values) ...vs,
  ];

  Future<void> _index(Score s) => base.putScoreSearch(
    s.id,
    title: s.title,
    composer: s.composer,
    era: s.era,
    tags: _tagsOf(s),
  );

  /// The id of value [name] in [category], adding it (not listed) if it's
  /// new.
  Future<int> _valueId(String category, String name) async {
    final key = foldValue(name);
    final known = _values[category]?[key];
    if (known != null) return known;
    final id = await base
        .into(base.categoryValues)
        .insert(
          db.CategoryValuesCompanion.insert(
            uid: newUid(),
            categoryUid: category,
            name: name,
            nameKey: key,
          ),
        );
    (_values[category] ??= {})[key] = id;
    return id;
  }

  /// Writes the libraries and their categories when any changed since
  /// [was]: a few rows, so all of them.
  Future<void> _saveLibraries(
    List<MusicLibrary> now,
    List<MusicLibrary> was,
  ) async {
    if (_sameOrder(now, was)) return;
    await base.delete(base.musicLibraries).go();
    await (base.delete(
      base.categories,
    )..where((r) => r.uid.equals(db.tagsCategory).not())).go();
    await base.batch(
      (b) => b.insertAll(base.musicLibraries, [
        for (final (i, l) in now.indexed)
          db.MusicLibrariesCompanion.insert(
            uid: l.uid,
            name: l.name,
            updatedAt: drift.Value(_date(l.updatedAt)),
            position: i,
          ),
      ]),
    );
    // Every value leaves its list, then the listed ones take their place.
    await (base.update(base.categoryValues)
          ..where((r) => r.categoryUid.equals(db.tagsCategory).not()))
        .write(const db.CategoryValuesCompanion(position: drift.Value(null)));
    for (final l in now) {
      for (final (i, c) in l.categories.indexed) {
        await base
            .into(base.categories)
            .insert(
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
          final id = await _valueId(c.uid, v);
          await (base.update(
            base.categoryValues,
          )..where((r) => r.id.equals(id))).write(
            db.CategoryValuesCompanion(
              name: drift.Value(v),
              position: drift.Value(j),
            ),
          );
        }
      }
    }
  }

  Future<void> _saveStones(
    Map<String, Map<String, DateTime>> now,
    Map<String, Map<String, DateTime>> was,
  ) async {
    for (final MapEntry(key: kind, value: stones) in now.entries) {
      final old = was[kind] ?? const {};
      final dropped = [
        for (final uid in old.keys)
          if (!stones.containsKey(uid)) uid,
      ];
      if (dropped.isNotEmpty) {
        await (base.delete(
          base.tombstones,
        )..where((r) => r.kind.equals(kind) & r.uid.isIn(dropped))).go();
      }
      for (final MapEntry(key: uid, value: at) in stones.entries) {
        if (old[uid] == at) continue;
        await base
            .into(base.tombstones)
            .insertOnConflictUpdate(
              db.TombstonesCompanion.insert(
                kind: kind,
                uid: uid,
                at: at.toIso8601String(),
              ),
            );
      }
    }
  }

  /// Forgets values no category lists and no score uses.
  Future<void> _dropUnusedValues() async {
    final unused = await base
        .customSelect(
          'SELECT id, category_uid, name_key FROM category_values '
          'WHERE position IS NULL '
          'AND id NOT IN (SELECT value_id FROM score_values)',
          readsFrom: {base.categoryValues, base.scoreValues},
        )
        .get();
    if (unused.isEmpty) return;
    await (base.delete(
          base.categoryValues,
        )..where((r) => r.id.isIn([for (final u in unused) u.read<int>('id')])))
        .go();
    for (final u in unused) {
      _values[u.read<String>('category_uid')]?.remove(
        u.read<String>('name_key'),
      );
    }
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
