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

  /// Finds out what of the libraries comes back though a side deleted it,
  /// which took it from its scores and setlists there: that isn't a change
  /// to them. They're settled once the scores are.
  Future<void> _librariesFirst() async {
    if (!_piecewise || !options.groups) return;
    final logged = plan.log.length;
    final byClock = {...plan.byClock};
    final had = {for (final s in SyncSide.values) s: plan.of(s).ops.length};
    await _groups(GroupKind.library);
    for (final side in SyncSide.values) {
      final ops = plan.of(side).ops;
      for (final o in ops.skip(had[side]!)) {
        if (o case PutGroup(isNew: true, :final group)) {
          _librariesBack[side]!.add(group.uid);
        }
      }
      ops.length = had[side]!;
    }
    plan.log.length = logged;
    plan.byClock
      ..clear()
      ..addAll(byClock);
  }

  /// Notes the values scores end up with: a category doesn't lose those.
  void _findValuesUsed() {
    const section = ScoreSection.details;
    for (final side in SyncSide.values) {
      final now = {
        for (final s in _snap(side).scores.values) s.uid: s.sections[section],
      };
      for (final o in plan.of(side).ops) {
        if (o case PutScore(:final score)) {
          if (score.sections[section] case final v?) now[score.uid] = v;
        } else if (o is TrashScore) {
          now.remove(o.uid);
        }
      }
      for (final v in now.values) {
        for (final e in categoryValuesIn(v?.data).entries) {
          (_valuesUsed[e.key] ??= {}).addAll([
            for (final x in e.value! as List) foldValue('$x'),
          ]);
        }
      }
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
    final one = hereFirst ? SyncSide.here : SyncSide.there;
    final (first, second) = hereFirst ? (ga, gb) : (gb, ga);
    final other = {for (final c in categoriesIn(second.data)) c['uid']: c};
    // Only [side] has it: the other deleted it, unless it's new or was
    // changed since.
    bool stays(Map<String, Object?> c, SyncSide side) {
      if ((was('category/${c['uid']}') ?? '').isEmpty) return true;
      final has = side == SyncSide.here ? a : b;
      if (categoryPieces(c).keys.every((n) => was(n) == has[n])) return false;
      _categoriesBack[side.other]!.add(c['uid']);
      return true;
    }

    // A value only one side has: the other deleted it, unless it's new or
    // a score has it.
    bool valueStays(Map<String, Object?> c, String v) =>
        (was(valuePiece(c, v)) ?? '').isEmpty ||
        (_valuesUsed[c['uid']]?.contains(foldValue(v)) ?? false);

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
        } else if (valueStays(c, v)) {
          values.add(v);
        }
      }
      values.addAll([
        for (final v in spelled.values)
          if (valueStays(d, v)) v,
      ]);
      final own = await here('category/${c['uid']}') == hereFirst;
      return {...own ? c : d, 'values': values};
    }

    final categories = [
      for (final c in categoriesIn(first.data))
        if (other.remove(c['uid']) case final d?)
          await joined(c, d)
        else if (stays(c, one))
          c,
      for (final c in other.values)
        if (stays(c, one.other)) c,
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

  /// Takes scores and setlists out of libraries neither side has once this
  /// sync is done: one put in a library another device had deleted would
  /// show in none.
  void _dropGoneLibraries() {
    if (options.direction != SyncDirection.twoWay) return;
    Set<String> after(SyncSide side) =>
        {
          ..._snap(side).libraries.keys,
          for (final o in plan.of(side).ops)
            if (o case PutGroup(kind: GroupKind.library, :final group))
              group.uid,
        }..removeAll([
          for (final o in plan.of(side).ops)
            if (o case DeleteGroup(kind: GroupKind.library, :final uid)) uid,
        ]);
    final known = after(SyncSide.here).union(after(SyncSide.there));
    if (known.isEmpty) return;
    for (final side in SyncSide.values) {
      _dropFromScores(side, known);
      _dropFromSetlists(side, known);
    }
  }

  /// Tells [plan] which libraries what it changes was in ([keepLibraries]).
  void _noteShelves() {
    for (final side in SyncSide.values) {
      final snap = _snap(side);
      final had = plan.shelves[side]!..libraries.addAll(snap.libraries.keys);
      for (final op in plan.of(side).ops) {
        if (op case PutScore(:final score)) {
          final v = snap.scores[score.uid]?.sections[ScoreSection.groups];
          if (v != null) had.scores[score.uid] = librariesIn(v.data);
        } else if (op case PutGroup(kind: GroupKind.setlist, :final group)) {
          if (snap.setlists[group.uid] case final own?) {
            had.setlists[group.uid] = own;
          }
        }
      }
    }
  }

  void _dropFromScores(SyncSide side, Set<String> known) {
    const section = ScoreSection.groups;
    final ops = plan.of(side).ops;
    final puts = {
      for (final (i, o) in ops.indexed)
        if (o is PutScore) o.score.uid: i,
    };
    final trashed = {
      for (final o in ops)
        if (o is TrashScore) o.uid,
    };
    for (final uid in {..._snap(side).scores.keys, ...puts.keys}) {
      if (trashed.contains(uid)) continue;
      final i = puts[uid];
      final op = i == null ? null : ops[i] as PutScore;
      final own = _snap(side).scores[uid];
      final v = op?.score.sections[section] ?? own?.sections[section];
      final had = librariesIn(v?.data);
      if (v == null || known.containsAll(had)) continue;
      final now = {
        section: SectionValue(
          at: _after(v.at, null),
          data: {'libraries': had.intersection(known).toList()..sort()},
        ),
      };
      if (op != null) {
        ops[i!] = PutScore(
          op.score.copyWith(sections: {...op.score.sections, ...now}),
          isNew: op.isNew,
          keepsNewer: op.keepsNewer,
        );
      } else {
        ops.add(PutScore(own!.copyWith(sections: now), isNew: false));
        _log(
          SyncEventKind.updating,
          name: own.title,
          uid: uid,
          side: side,
          lane: Lane.groups,
        );
      }
    }
  }

  void _dropFromSetlists(SyncSide side, Set<String> known) {
    final ops = plan.of(side).ops;
    final puts = {
      for (final (i, o) in ops.indexed)
        if (o case PutGroup(kind: GroupKind.setlist, :final group))
          group.uid: i,
    };
    final trashed = {
      for (final o in ops)
        if (o case DeleteGroup(kind: GroupKind.setlist, :final uid)) uid,
    };
    for (final uid in {..._snap(side).setlists.keys, ...puts.keys}) {
      if (trashed.contains(uid)) continue;
      final i = puts[uid];
      final op = i == null ? null : ops[i] as PutGroup;
      final g = op?.group ?? _snap(side).setlists[uid]!;
      final library = g.data['library'] ?? '';
      if (library == '' || known.contains(library)) continue;
      final now = SideGroup(
        uid: uid,
        name: g.name,
        at: _after(g.at, null),
        recovered: g.recovered,
        data: {...g.data}..remove('library'),
      );
      if (op != null) {
        ops[i!] = PutGroup(GroupKind.setlist, now, isNew: op.isNew);
      } else {
        _putGroup(side, GroupKind.setlist, now, isNew: false);
      }
    }
  }
}
