part of 'planner.dart';

/// Settling libraries.
extension on Planner {
  /// Settles library [ga] here and [gb] there: its name and categories
  /// piece by piece ([_mergedLibrary]) or else as any group, and its setlist folders' order by their own date, so
  /// arranging setlists on one device never undoes a change to the
  /// categories on another. The order is never asked about.
  Future<void> _library(SideGroup ga, SideGroup gb) async {
    Map<String, Object?> rest(SideGroup g) =>
        {...g.data}..remove(libraryFoldersKey);
    SyncSide? winner;
    Map<String, Object?>? merged;
    final alike = contentKey(rest(ga)) == contentKey(rest(gb));
    final renamed = SyncSide.values.any((s) => _renamedIn[s]!.contains(ga.uid));
    if (_piecewise) {
      if (!alike || renamed) merged = await _mergedLibrary(ga, gb);
    } else if (!alike) {
      winner = await _decide(
        MergeQuestion(
          kind: QuestionKind.group,
          uid: ga.uid,
          title: ga.name,
          groupKind: GroupKind.library,
          here: ga,
          there: gb,
          hereAt: ga.at,
          thereAt: gb.at,
        ),
        changed: _changedGroup(GroupKind.library, ga, gb),
      );
    }
    final (fa, fb) = (ga.data[libraryFoldersKey], gb.data[libraryFoldersKey]);
    final ordered = contentKey(fa) == contentKey(fb)
        ? null
        : switch (options.rule) {
            MergeRule.alwaysThis => SyncSide.here,
            MergeRule.alwaysOther => SyncSide.there,
            _ => _newerFolders(fa, fb),
          };
    if (ordered != null && options.rule == MergeRule.newest) {
      plan.byClock.add((lane: Lane.groups, uid: ga.uid));
    }
    for (final side in SyncSide.values) {
      if (!writable(side)) continue;
      final (mine, theirs) = side == SyncSide.here ? (ga, gb) : (gb, ga);
      SideGroup? change;
      if (merged != null) {
        bool has(SideGroup g) => contentKey(rest(g)) == contentKey(merged);
        if (!has(mine) || _renamedIn[side]!.contains(ga.uid)) {
          change = _outdatingGroup(
            SideGroup(
              uid: ga.uid,
              name: '${merged['name'] ?? ''}',
              // Dated as the side that has it already, else after both.
              at: has(theirs) ? theirs.at : _after(ga.at, gb.at),
              data: merged,
            ),
            mine,
          );
        }
      } else if (winner == side.other) {
        change = _outdatingGroup(theirs, mine);
      }
      if (change == null && ordered != side.other) continue;
      final from = change ?? mine;
      final folders =
          (ordered == side.other ? theirs : mine).data[libraryFoldersKey];
      _putGroup(
        side,
        GroupKind.library,
        SideGroup(
          uid: from.uid,
          name: from.name,
          at: from.at,
          data: {...rest(from), libraryFoldersKey: ?folders},
        ),
        isNew: false,
      );
    }
  }

  /// Whose setlist folders were arranged last; alike, the larger content,
  /// so both sides pick the same.
  SyncSide _newerFolders(Object? here, Object? there) {
    DateTime at(Object? f) =>
        DateTime.tryParse(f is Map ? f['at'] as String? ?? '' : '')?.toUtc() ??
        DateTime.utc(1970);
    final order = at(here).compareTo(at(there));
    if (order != 0) return order > 0 ? SyncSide.here : SyncSide.there;
    return contentKey(here).compareTo(contentKey(there)) >= 0
        ? SyncSide.here
        : SyncSide.there;
  }

  /// What the pieces of library [ga] here and [gb] there were after the
  /// last sync.
  PieceWas _libraryWas(SideGroup ga, SideGroup gb) {
    const kind = GroupKind.library;
    return piecesWere(
      memory?.groups,
      SyncMemory.groupPart(kind, ga.uid),
      (groupKeyOf(kind, ga), libraryPieces(ga)),
      (groupKeyOf(kind, gb), libraryPieces(gb)),
    );
  }

  /// The name and categories library [ga] here and [gb] there both get: each
  /// category and value either has, but for those deleted on one since the
  /// last sync.
  Future<Map<String, Object?>> _mergedLibrary(
    SideGroup ga,
    SideGroup gb,
  ) async {
    final (a, b) = (libraryPieces(ga), libraryPieces(gb));
    final was = _libraryWas(ga, gb);
    Future<SyncSide> from(String piece) async => (await _decide(
      MergeQuestion(
        kind: QuestionKind.group,
        uid: ga.uid,
        title: ga.name,
        groupKind: GroupKind.library,
        here: ga,
        there: gb,
        hereAt: ga.at,
        thereAt: gb.at,
      ),
      changed: Planner._pieceFrom(piece, was, a, b),
    ))!;
    Future<bool> here(String piece) async =>
        a[piece] == b[piece] || await from(piece) == SyncSide.here;
    // In the order of the side that arranged them.
    final hereFirst = await here('order');
    final (x, y) = hereFirst ? (a, b) : (b, a);
    final (first, second) = hereFirst ? (ga, gb) : (gb, ga);
    final other = {for (final c in categoriesIn(second.data)) c['uid']: c};
    // Only one side has it: the other deleted it, unless it's new or was
    // changed since.
    bool stays(Map<String, Object?> c, Pieces has) {
      final names = categoryPieces(c);
      return (was('category/${c['uid']}') ?? '').isEmpty ||
          names.keys.any((n) => was(n) != has[n]);
    }

    Future<Map<String, Object?>> joined(
      Map<String, Object?> c,
      Map<String, Object?> d,
    ) async {
      final values = <String>[];
      final spelled = {for (final v in valuesOf(d)) foldValue(v): v};
      for (final v in valuesOf(c)) {
        final piece = valuePiece(c, v);
        final theirs = spelled.remove(foldValue(v));
        if (theirs != null) {
          values.add(await here(piece) == hereFirst ? v : theirs);
        } else if ((was(piece) ?? '').isEmpty) {
          values.add(v);
        }
      }
      values.addAll([
        for (final v in spelled.values)
          if ((was(valuePiece(d, v)) ?? '').isEmpty) v,
      ]);
      final own = await here('category/${c['uid']}') == hereFirst;
      return {...own ? c : d, 'values': values};
    }

    final categories = [
      for (final c in categoriesIn(first.data))
        if (other.remove(c['uid']) case final d?)
          await joined(c, d)
        else if (stays(c, x))
          c,
      for (final c in other.values)
        if (stays(c, y)) c,
    ];
    final name = (await here('name') ? ga : gb).data['name'];
    return {
      ...first.data,
      'name': name,
      if (categories.isNotEmpty) 'categories': categories,
    }..removeWhere(
      (k, _) =>
          k == libraryFoldersKey || k == 'categories' && categories.isEmpty,
    );
  }

  /// Before a library's first sync, the categories both sides gave the same
  /// name are one: they take one uid, in the library and on its scores. Not
  /// when several could be the one.
  void _matchCategories() {
    if (!_piecewise || !options.groups || !options.details) return;
    for (final uid in here.libraries.keys) {
      final (ga, gb) = (here.libraries[uid]!, there.libraries[uid]);
      if (gb == null || _libraryWas(ga, gb)(piecesKnown) != null) continue;
      final (a, b) = (categoriesIn(ga.data), categoriesIn(gb.data));
      final shared = {for (final c in a) c['uid']}
          .intersection({for (final c in b) c['uid']});
      List<Map<String, Object?>> named(
        List<Map<String, Object?>> list,
        Object? name,
      ) => [
        for (final c in list)
          if (sameValue('${c['name']}', '$name')) c,
      ];
      for (final c in a) {
        if ('${c['name'] ?? ''}'.trim().isEmpty) continue;
        final (mine, theirs) = (named(a, c['name']), named(b, c['name']));
        if (mine.length != 1 || theirs.length != 1) continue;
        final (x, y) = ('${c['uid']}', '${theirs.single['uid']}');
        if (shared.contains(x) || shared.contains(y)) continue;
        // A folder's is the one other devices know.
        final keepsTheirs = thereIsFolder || y.compareTo(x) < 0;
        keepsTheirs
            ? _renameCategory(SyncSide.here, uid, x, y)
            : _renameCategory(SyncSide.there, uid, y, x);
      }
    }
  }

  /// Gives category [from] of library [uid] on [side] the uid [to].
  void _renameCategory(SyncSide side, String uid, String from, String to) {
    final snap = _snap(side);
    final l = snap.libraries[uid]!;
    snap.libraries[uid] = SideGroup(
      uid: l.uid,
      name: l.name,
      at: l.at,
      data: {
        ...l.data,
        'categories': [
          for (final c in categoriesIn(l.data))
            c['uid'] == from ? {...c, 'uid': to} : c,
        ],
      },
    );
    _renamedIn[side]!.add(uid);
    plan.categoryUids[side]!.add((library: uid, from: from, to: to));
    for (final s in [...snap.scores.values]) {
      final v = s.sections[ScoreSection.details];
      final now = withCategoryUid(v, from, to);
      if (v == null || now == null || identical(now, v)) continue;
      snap.scores[s.uid] = s.copyWith(
        sections: {...s.sections, ScoreSection.details: now},
      );
      plan.renamedValues[side]![s.uid] = snap.scores[s.uid]!;
    }
  }
}
