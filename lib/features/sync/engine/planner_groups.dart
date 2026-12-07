part of 'planner.dart';

/// Settling setlists and libraries.
extension on Planner {
  Map<String, SideGroup> _groupsOf(Snapshot s, GroupKind k) =>
      k == GroupKind.setlist ? s.setlists : s.libraries;

  Map<String, DateTime> _goneOf(Snapshot s, GroupKind k) =>
      k == GroupKind.setlist ? s.goneSetlists : s.goneLibraries;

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

  Future<void> _groups(GroupKind kind) async {
    final a = _groupsOf(here, kind);
    final b = _groupsOf(there, kind);
    for (final uid in {...a.keys, ...b.keys}) {
      final ga = a[uid];
      final gb = b[uid];
      if (ga != null && gb != null) {
        if (options.rule == MergeRule.onlyNew) continue;
        if (_keyOf(ga) == _keyOf(gb)) continue;
        final winner = await _decide(
          MergeQuestion(
            kind: QuestionKind.group,
            uid: ga.uid,
            title: ga.name,
            groupKind: kind,
            here: ga,
            there: gb,
            hereAt: ga.at,
            thereAt: gb.at,
          ),
        );
        if (winner == null || !writable(winner.other)) continue;
        final from = winner == SyncSide.here ? ga : gb;
        final into = winner == SyncSide.here ? gb : ga;
        _putGroup(winner.other, kind, _notesKept(from, into), isNew: false);
      } else {
        final side = ga != null ? SyncSide.here : SyncSide.there;
        final g = (ga ?? gb)!;
        await _groupOnOneSide(
          side,
          kind,
          g,
          _goneOf(_snap(side.other), kind)[uid],
        );
      }
    }
  }

  /// [from] as written over [into]: [into]'s notes kept when notes don't
  /// sync.
  SideGroup _notesKept(SideGroup from, SideGroup into) {
    if (options.notes) return from;
    return SideGroup(
      uid: from.uid,
      name: from.name,
      at: from.at,
      data: {...from.data, 'notes': into.data['notes'] ?? ''},
    );
  }

  Future<void> _groupOnOneSide(
    SyncSide side,
    GroupKind kind,
    SideGroup g,
    DateTime? goneAt,
  ) async {
    final other = side.other;
    final deleted = goneAt != null && goneAt.isAfter(g.at);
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
          hereAt: side == SyncSide.here ? g.at : goneAt,
          thereAt: side == SyncSide.there ? g.at : goneAt,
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
    if (keep == true && writable(other) && SyncRules.adds(options)) {
      _putGroup(other, kind, options.notes ? g : _blankNotes(g), isNew: true);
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
              at: goneAt ?? DateTime.now().toUtc(),
            ),
          );
      _log(SyncEventKind.deletingGroup, name: g.name, uid: g.uid, side: side);
    }
  }

  SideGroup _blankNotes(SideGroup g) => SideGroup(
    uid: g.uid,
    name: g.name,
    at: g.at,
    data: _withoutNotes(g.data),
  );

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
