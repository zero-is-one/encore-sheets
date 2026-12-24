part of 'library.dart';

/// Reading the saved library back ([LibraryStore]).
extension LibraryStoreRead on LibraryStore {
  /// Reads the saved library, or null if nothing has been saved yet (throws
  /// when it only seems so, its state being lost): in one transaction, so a save landing meanwhile is in it whole or not at all.
  Future<Library?> read() => base.reading(_read);

  Future<Library?> _read() async {
    final state = await (base.select(
      base.libraryState,
    )..where((r) => r.key.equals('state'))).getSingleOrNull();
    if (state == null) {
      final any = await base
          .customSelect(
            'SELECT EXISTS (SELECT 1 FROM scores) '
            'OR EXISTS (SELECT 1 FROM setlists) AS found',
          )
          .getSingle();
      // Taken for a new library, the first save would empty it.
      if (any.read<bool>('found')) {
        throw StateError('The library lacks its state');
      }
      return null;
    }
    final j = (jsonDecode(state.value) as Map).cast<String, Object?>();
    final arrived = (j['arrived'] as Map?) ?? const {};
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
        trash.add((
          score: s,
          deletedAt: at,
          arrivedAt: _parse(arrived[r.uid] as String?),
        ));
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
    final setlistTrash = <TrashedSetlist>[];
    for (final r in await (base.select(
      base.setlists,
    )..orderBy([(r) => drift.OrderingTerm(expression: r.sortKey)])).get()) {
      final l = _setlistOf(r, entries[r.id] ?? const []);
      if (_parse(r.trashedAt) case final at?) {
        setlistTrash.add((
          setlist: l,
          deletedAt: at,
          arrivedAt: _parse(arrived[r.uid] as String?),
        ));
      } else {
        setlists.add(l);
        saved.setlistKeys[r.id] = r.sortKey;
      }
    }
    LibrarySetlistTrash._newestFirst(setlistTrash);
    final stones = <String, Map<String, DateTime>>{
      'scores': {},
      'setlists': {},
      'libraries': {},
    };
    for (final r in await base.select(base.tombstones).get()) {
      final at = _parse(r.at);
      if (at != null) (stones[r.kind] ??= {})[r.uid] = at;
    }
    final lib = Library._(
      scores: scores,
      setlists: setlists,
      trash: trash,
      setlistTrash: setlistTrash,
      libraries: await _readLibraries(valueById.values),
      goneScores: stones['scores']!,
      goneSetlists: stones['setlists']!,
      goneLibraries: stones['libraries']!,
      recoveredSetlists: {
        for (final e in ((j['recovered'] as Map?) ?? const {}).entries)
          e.key as String: ?_parse(e.value as String?),
      },
      current: j['current'] as String? ?? '',
      recents: {
        for (final e in ((j['recents'] as Map?) ?? const {}).entries)
          e.key as String: [...(e.value as List).cast<int>()],
      },
      activeSetlistId: j['active'] as String?,
      activePosition: j['position'] as int? ?? 1,
      lastSetlistId: j['last'] as String?,
      lastPosition: j['lastPosition'] as int?,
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
      ..setlistTrash = {for (final x in taken.setlistTrash) x.setlist.id: x}
      ..setlistOrder = [for (final l in taken.setlists) l.id]
      ..libraries = taken.libraries
      ..stones = taken.stones
      ..state = taken.state;
    saved.firstTrashKey = saved.trashKeys[saved.trashOrder.firstOrNull] ?? 0;
    saved.firstKey = saved.scoreKeys[saved.scoreOrder.firstOrNull] ?? 0;
    _owner = lib;
    _full = false;
    return lib;
  }

  /// What the last save wrote in [LibraryStore._savedKey] (null: none
  /// yet), so a score window can tell the library changed.
  Future<String?> savedMark() async =>
      (await (base.select(base.libraryState)
                ..where((r) => r.key.equals(LibraryStore._savedKey)))
              .getSingleOrNull())
          ?.value;

  /// Fills the score search index, if it's missing any of [l]'s scores
  /// (a database from before it existed), after the saves queued: in the
  /// background, not before the library shows.
  void indexInBackground(Library l) {
    final scores = [...l._scores, ...l._trash.map((t) => t.score)];
    _writing = _writing.then((_) async {
      try {
        await _indexAll(scores);
      } on Object catch (e) {
        debugPrint('Could not index the library: $e');
      }
    });
  }

  /// Makes the search indexes anew, one of them being damaged: they hold
  /// nothing of their own, but no copy of the database can be made with
  /// them. The text of the pages is read again in the background.
  Future<void> renewSearch(Library l) async {
    await base.renewSearch();
    await _indexAll([...l._scores, ...l._trash.map((t) => t.score)]);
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

  /// Fills the score search index when it doesn't hold every score (a
  /// database from before it existed).
  Future<void> _indexAll(List<Score> scores) async {
    final row = await base
        .customSelect('SELECT count(*) AS n FROM score_search')
        .getSingle();
    if (row.read<int>('n') == scores.length) return;
    await base.batch((b) {
      b.customStatement('DELETE FROM score_search');
      for (final s in scores) {
        _index(b, s);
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
          folders: SetlistFolders.fromJson(jsonDecode(r.folders)),
        ),
    ];
  }
}
