part of 'library.dart';

/// Reading the saved library back ([LibraryStore]).
extension LibraryStoreRead on LibraryStore {
  /// Reads the saved library, or null if nothing has been saved yet.
  Future<Library?> read() async {
    final state = await (base.select(
      base.libraryState,
    )..where((r) => r.key.equals('state'))).getSingleOrNull();
    if (state == null) return null;
    final libraryLinks = <int, List<String>>{};
    for (final r in await (base.select(
      base.scoreLibraries,
    )..orderBy([(r) => drift.OrderingTerm(expression: r.position)])).get()) {
      (libraryLinks[r.scoreId] ??= []).add(r.libraryUid);
    }
    final values = await base.select(base.categoryValues).get();
    _values.clear();
    final valueById = <int, db.CategoryValueRow>{};
    for (final v in values) {
      valueById[v.id] = v;
      (_values[v.categoryUid] ??= {})[v.nameKey] = v.id;
    }
    final tags = <int, List<String>>{};
    final categories = <int, Map<String, List<String>>>{};
    for (final r in await (base.select(
      base.scoreValues,
    )..orderBy([(r) => drift.OrderingTerm(expression: r.position)])).get()) {
      final v = valueById[r.valueId]!;
      if (v.categoryUid == db.tagsCategory) {
        (tags[r.scoreId] ??= []).add(v.name);
      } else {
        ((categories[r.scoreId] ??= {})[v.categoryUid] ??= []).add(v.name);
      }
    }
    final scores = <Score>[];
    final trash = <TrashedScore>[];
    final saved = _Saved();
    for (final r in await (base.select(
      base.scores,
    )..orderBy([(r) => drift.OrderingTerm(expression: r.sortKey)])).get()) {
      final s = _scoreOf(
        r,
        tags: tags[r.id] ?? const [],
        categories: categories[r.id] ?? const {},
        libraries: libraryLinks[r.id] ?? const [],
      );
      if (_parse(r.trashedAt) case final at?) {
        trash.add((score: s, deletedAt: at));
        saved.trashKeys[r.id] = r.sortKey;
      } else {
        scores.add(s);
        saved.scoreKeys[r.id] = r.sortKey;
      }
    }
    final entries = <String, List<int>>{};
    for (final r in await (base.select(
      base.setlistEntries,
    )..orderBy([(r) => drift.OrderingTerm(expression: r.position)])).get()) {
      (entries[r.setlistId] ??= []).add(r.scoreId);
    }
    final setlists = <Setlist>[];
    for (final r in await (base.select(
      base.setlists,
    )..orderBy([(r) => drift.OrderingTerm(expression: r.sortKey)])).get()) {
      setlists.add(_setlistOf(r, entries[r.id] ?? const []));
      saved.setlistKeys[r.id] = r.sortKey;
    }
    final stones = <String, Map<String, DateTime>>{
      'scores': {},
      'setlists': {},
      'libraries': {},
    };
    for (final r in await base.select(base.tombstones).get()) {
      final at = _parse(r.at);
      if (at != null) (stones[r.kind] ??= {})[r.uid] = at;
    }
    final j = (jsonDecode(state.value) as Map).cast<String, Object?>();
    final lib = Library._(
      scores: scores,
      setlists: setlists,
      trash: trash,
      libraries: await _readLibraries(valueById.values),
      goneScores: stones['scores']!,
      goneSetlists: stones['setlists']!,
      goneLibraries: stones['libraries']!,
      current: j['current'] as String? ?? '',
      recents: {
        for (final e in ((j['recents'] as Map?) ?? const {}).entries)
          e.key as String: [...(e.value as List).cast<int>()],
      },
      activeSetlistId: j['active'] as String?,
      activePosition: j['position'] as int? ?? 1,
    );
    // What's in memory now is what's saved (a score given its missing
    // dates on loading is saved with its next change).
    final taken = LibraryStore._take(lib);
    _saved = saved
      ..scores = {for (final s in taken.scores) s.id: s}
      ..trash = {for (final x in taken.trash) x.score.id: x}
      ..scoreOrder = [for (final s in taken.scores) s.id]
      ..trashOrder = [for (final x in taken.trash) x.score.id]
      ..setlists = {for (final l in taken.setlists) l.id: l}
      ..setlistOrder = [for (final l in taken.setlists) l.id]
      ..libraries = taken.libraries
      ..stones = taken.stones
      ..state = taken.state;
    _full = false;
    if (!AppStorage.readOnly) {
      await _indexAll([...scores, ...trash.map((t) => t.score)]);
    }
    return lib;
  }

  /// Fills the score search index when it doesn't hold every score (a
  /// database from before it existed).
  Future<void> _indexAll(List<Score> scores) async {
    final row = await base
        .customSelect('SELECT count(*) AS n FROM score_search')
        .getSingle();
    if (row.read<int>('n') == scores.length) return;
    await base.transaction(() async {
      await base.customStatement('DELETE FROM score_search');
      for (final s in scores) {
        await _index(s);
      }
    });
  }

  Future<List<MusicLibrary>> _readLibraries(
    Iterable<db.CategoryValueRow> values,
  ) async {
    final listed = <String, List<db.CategoryValueRow>>{};
    for (final v in values) {
      if (v.position != null) (listed[v.categoryUid] ??= []).add(v);
    }
    for (final l in listed.values) {
      l.sort((a, b) => a.position!.compareTo(b.position!));
    }
    final cats = <String, List<ScoreCategory>>{};
    for (final c in await (base.select(
      base.categories,
    )..orderBy([(r) => drift.OrderingTerm(expression: r.position)])).get()) {
      if (c.uid == db.tagsCategory) continue;
      (cats[c.libraryUid] ??= []).add(
        ScoreCategory(
          uid: c.uid,
          name: c.name,
          color: c.color,
          single: c.single,
          values: [
            for (final v in listed[c.uid] ?? const <db.CategoryValueRow>[])
              v.name,
          ],
        ),
      );
    }
    return [
      for (final r in await (base.select(
        base.musicLibraries,
      )..orderBy([(r) => drift.OrderingTerm(expression: r.position)])).get())
        MusicLibrary(
          uid: r.uid,
          name: r.name,
          updatedAt: _parse(r.updatedAt),
          categories: cats[r.uid] ?? const [],
        ),
    ];
  }
}
