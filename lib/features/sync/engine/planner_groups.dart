part of 'planner.dart';

/// Settling setlists, libraries and blank papers.
extension on Planner {
  /// [g] as compared: without its notes when notes don't sync.
  String _keyOf(SideGroup g) {
    if (options.notes) return g.key;
    return SideGroup(
      uid: g.uid,
      name: g.name,
      at: g.at,
      data: _withoutNotes(g.data),
    ).key;
  }

  static Map<String, Object?> _withoutNotes(Map<String, Object?> d) => {
    ...d,
    'notes': '',
    if (d['entries'] case final List<Object?> e)
      'entries': [
        for (final x in e)
          {...(x! as Map).cast<String, Object?>()}..remove('n'),
      ],
  };

  /// The one side that changed group [a] (here) or [b] (there) since the
  /// last sync, when that's known. Without notes, setlists aren't
  /// remembered: the dates decide.
  SyncSide? _changedGroup(GroupKind kind, SideGroup a, SideGroup b) {
    if (kind == GroupKind.setlist && !options.notes) return null;
    return Planner._onlyChanged(
      memory?.groups[SyncMemory.groupPart(kind, a.uid)],
      groupKeyOf(kind, a),
      groupKeyOf(kind, b),
    );
  }

  /// [from] as written over [into]: dated after it, as [_outdating].
  SideGroup _outdatingGroup(SideGroup from, SideGroup into) =>
      options.rule != MergeRule.newest || from.at.isAfter(into.at)
      ? from
      : SideGroup(
          uid: from.uid,
          name: from.name,
          at: into.at.add(const Duration(milliseconds: 1)),
          data: from.data,
          key: from.key,
        );

  Future<void> _groups(GroupKind kind) async {
    final a = groupsOf(here, kind);
    final b = groupsOf(there, kind);
    for (final uid in {...a.keys, ...b.keys}) {
      final ga = a[uid];
      final gb = b[uid];
      if (ga != null && gb != null) {
        if (options.rule == MergeRule.onlyNew) continue;
        if (kind == GroupKind.library) {
          await _library(ga, gb);
          continue;
        }
        if (kind == GroupKind.paper) {
          await _paper(ga, gb);
          continue;
        }
        await _setlist(ga, gb);
      } else {
        final side = ga != null ? SyncSide.here : SyncSide.there;
        final g = (ga ?? gb)!;
        await _groupOnOneSide(
          side,
          kind,
          g,
          goneOf(_snap(side.other), kind)[uid],
        );
      }
    }
  }

  /// Settles library [ga] here and [gb] there: its name and categories as
  /// any group, and its setlist folders' order by their own date, so
  /// arranging setlists on one device never undoes a change to the
  /// categories on another. The order is never asked about.
  Future<void> _library(SideGroup ga, SideGroup gb) async {
    Map<String, Object?> rest(SideGroup g) =>
        {...g.data}..remove(libraryFoldersKey);
    SyncSide? winner;
    if (contentKey(rest(ga)) != contentKey(rest(gb))) {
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
      if (winner != side.other && ordered != side.other) continue;
      final from = winner == side.other ? _outdatingGroup(theirs, mine) : mine;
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

  /// Settles paper [ga] here and [gb] there: renamed (or its PDF replaced)
  /// on one of them, as any group. A side missing its PDF gets the other's
  /// without asking.
  Future<void> _paper(SideGroup ga, SideGroup gb) async {
    SideGroup whole(SideGroup g, SideGroup other) =>
        g.pdf != null || other.pdf == null
        ? g
        : SideGroup(
            uid: g.uid,
            name: g.name,
            at: g.at,
            data: {...g.data, 'pdf': other.pdf!.toJson()},
          );
    final (a, b) = (whole(ga, gb), whole(gb, ga));
    SyncSide? winner;
    if (a.key != b.key) {
      winner = await _decide(
        MergeQuestion(
          kind: QuestionKind.group,
          uid: ga.uid,
          title: ga.name,
          groupKind: GroupKind.paper,
          here: a,
          there: b,
          hereAt: ga.at,
          thereAt: gb.at,
        ),
        changed: _changedGroup(GroupKind.paper, a, b),
      );
    }
    for (final side in SyncSide.values) {
      if (!writable(side)) continue;
      final (has, mine, theirs) = side == SyncSide.here
          ? (ga, a, b)
          : (gb, b, a);
      final want = winner == side.other ? _outdatingGroup(theirs, mine) : mine;
      if (want.key == has.key) continue;
      _putGroup(side, GroupKind.paper, want, isNew: false);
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

  /// [from] as written over [into]: [into]'s notes kept, its empty slots'
  /// too, when notes don't sync.
  SideGroup _notesKept(SideGroup from, SideGroup into) {
    if (options.notes) return from;
    return _withNotes(from, {
      ..._withoutNotes(from.data),
      'notes': into.data['notes'] ?? '',
      if (from.data['entries'] is List)
        'entries': _slotNotesKept(from.entries, into.entries),
    });
  }

  /// [from] with other notes, as in [data]. Without any, it's a little older
  /// than [from] when that has some: once notes do sync, they're the newer.
  static SideGroup _withNotes(SideGroup from, Map<String, Object?> data) {
    bool noted(Map<String, Object?> d) =>
        '${d['notes'] ?? ''}'.isNotEmpty ||
        [...?(d['entries'] as List?)]
            .any((e) => '${(e as Map)['n'] ?? ''}'.isNotEmpty);
    return SideGroup(
      uid: from.uid,
      name: from.name,
      recovered: from.recovered,
      at: noted(from.data) && !noted(data)
          ? from.at.subtract(const Duration(milliseconds: 1))
          : from.at,
      data: data,
    );
  }

  /// [entries] with the notes of the empty slots of [own]. They have nothing
  /// to tell them apart: with as many as before, in order; else each takes
  /// the note of one that had the same score before or after it, and those
  /// left the notes left.
  static List<Map<String, Object?>> _slotNotesKept(
    List<Map<String, Object?>> entries,
    List<Map<String, Object?>> own,
  ) {
    List<int> slots(List<Map<String, Object?>> l) => [
      for (final (i, e) in l.indexed)
        if (e['u'] == null) i,
    ];
    Object? at(List<Map<String, Object?>> l, int i) =>
        i < 0 || i >= l.length ? null : l[i]['u'];
    final (to, from) = (slots(entries), slots(own));
    final notes = <int, Object?>{};
    void give(bool Function(int slot, int was) fits) {
      for (final i in to) {
        if (notes.containsKey(i)) continue;
        final k = from.indexWhere((k) => fits(i, k));
        if (k >= 0) notes[i] = own[from.removeAt(k)]['n'];
      }
    }

    if (to.length != from.length) {
      for (final step in const [-1, 1]) {
        give((i, k) {
          final u = at(entries, i + step);
          return u != null && u == at(own, k + step);
        });
      }
    }
    give((_, _) => true);
    return [
      for (final (i, e) in entries.indexed)
        e['u'] == null ? {'n': notes[i] ?? ''} : ({...e}..remove('n')),
    ];
  }

  Future<void> _groupOnOneSide(
    SyncSide side,
    GroupKind kind,
    SideGroup g,
    DateTime? goneAt,
  ) async {
    final other = side.other;
    // Unchanged since the last sync, the deletion is what's new; unless it
    // was recovered after that.
    final untouched =
        goneAt != null &&
        options.rule == MergeRule.newest &&
        !(g.recovered?.isAfter(goneAt) ?? false) &&
        _untouchedGroup(kind, g);
    final deleted =
        goneAt != null && (untouched || goneAt.isAfter(g.lastEdited));
    if (goneAt != null && options.rule == MergeRule.newest && !untouched) {
      plan.byClock.add((lane: Lane.groups, uid: g.uid));
    }
    bool? keep;
    if (options.rule.asks && (options.rule == MergeRule.ask || deleted)) {
      final pick = await _decide(
        MergeQuestion(
          kind: QuestionKind.groupOnlyOne,
          uid: g.uid,
          title: g.name,
          groupKind: kind,
          here: side == SyncSide.here ? g : null,
          there: side == SyncSide.there ? g : null,
          hereAt: side == SyncSide.here ? g.lastEdited : goneAt,
          thereAt: side == SyncSide.there ? g.lastEdited : goneAt,
          onlyOn: side,
        ),
      );
      keep = pick == null ? null : pick == side;
    } else if (options.rule.asks || options.rule == MergeRule.onlyNew) {
      keep = deleted ? null : true;
    } else if (deleted) {
      final winner = switch (options.rule) {
        MergeRule.alwaysThis => SyncSide.here,
        MergeRule.alwaysOther => SyncSide.there,
        _ => other,
      };
      keep = winner == side;
    } else {
      keep = writable(other);
    }
    // A paper is nothing without its PDF.
    if (keep == true && kind == GroupKind.paper && g.pdf == null) return;
    if (keep == true && writable(other) && SyncRules.adds(options)) {
      final whole = options.notes || kind == GroupKind.paper;
      final put = whole ? g : _blankNotes(g);
      _putGroup(
        other,
        kind,
        kind == GroupKind.setlist && _staysGone(goneAt, g.lastEdited)
            ? put.recoveredAt(_recoveredNow(goneAt!))
            : put,
        isNew: true,
      );
    } else if (keep == false &&
        writable(side) &&
        (options.rule.asks || SyncRules.deletes(options))) {
      plan
          .of(side)
          .ops
          .add(
            DeleteGroup(
              kind,
              uid: g.uid,
              name: g.name,
              at: goneAt == null
                  ? now.toUtc()
                  : untouched
                  ? _after(goneAt, g.lastEdited)
                  : goneAt,
            ),
          );
      _log(SyncEventKind.deletingGroup, name: g.name, uid: g.uid, side: side);
    }
  }

  /// Whether [g] is as it was after the last sync. (Without notes, setlists
  /// aren't remembered.)
  bool _untouchedGroup(GroupKind kind, SideGroup g) =>
      (kind != GroupKind.setlist || options.notes) &&
      memory?.groups[SyncMemory.groupPart(kind, g.uid)] == groupKeyOf(kind, g);

  SideGroup _blankNotes(SideGroup g) => _withNotes(g, _withoutNotes(g.data));

  void _putGroup(
    SyncSide side,
    GroupKind kind,
    SideGroup g, {
    required bool isNew,
  }) {
    plan.of(side).ops.add(PutGroup(kind, g, isNew: isNew));
    _log(
      isNew ? SyncEventKind.addingGroup : SyncEventKind.updatingGroup,
      name: g.name,
      uid: g.uid,
      side: side,
    );
  }
}
