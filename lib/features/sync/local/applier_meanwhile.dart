part of 'applier.dart';

/// What the user changes while a sync makes its own changes.
extension on LocalApplier {
  /// Whether the user deleted score [uid] since this began: that's the
  /// later, and goes by the next sync.
  bool _deletedSince(_ScorePuts puts, String uid) {
    if (!_had.containsKey(uid) || _hadTrashed.contains(uid)) return false;
    final s = puts.byUid(uid);
    return s == null || puts.lib.isTrashed(s.id);
  }

  /// When what's on the pages of [s] and of its pieces was edited.
  String _pagesDate(Score s) {
    final lib = Library.shared;
    return [
      for (final x in [
        lib.tryById(s.id) ?? s,
        ...lib.itemsOf(s),
        ...lib.trashedItemsOf(s),
      ])
        for (final section in const [
          ScoreSection.details,
          ScoreSection.annotations,
        ])
          x.editedAt(section),
    ].join(' ');
  }

  /// Keeps [s] once more, as [doc] is about to replace its pages, when
  /// they were marked since [_keepVersion].
  Future<void> _keepEdits(Score s, SectionValue doc) async {
    final lib = Library.shared;
    await _saveEdits([
      for (final x in [s, ...lib.itemsOf(s), ...lib.trashedItemsOf(s)]) ...[
        'marks/${x.id}',
        'ink/${x.id}',
      ],
    ]);
    final had = _versions[s.uid];
    if (had == null || had == _pagesDate(s)) return;
    _versions[s.uid] = _pagesDate(s);
    await _keepVersion(lib.tryById(s.id) ?? s, doc);
  }

  /// What of [parts] goes over [existing], edited since this began: what the
  /// user edited is the later, and goes by the next sync. With other pages,
  /// what's on them goes all the same, and the details are merged when
  /// they're put in ([_before]).
  Map<ScoreSection, SectionValue> _notEdited(
    Score existing,
    Map<ScoreSection, SectionValue> parts,
  ) {
    final had = _had[existing.uid]?.edited;
    if (had == null) return parts;
    bool mine(ScoreSection s) => existing.edited[s] != had[s];
    final repaged = parts.containsKey(ScoreSection.document);
    if (repaged && mine(ScoreSection.document)) {
      _ownPages.add(existing.uid);
      return const {};
    }
    if (repaged &&
        parts.containsKey(ScoreSection.audio) &&
        mine(ScoreSection.audio)) {
      _keepsOldTurns(existing);
    }
    const onPages = {
      ScoreSection.document,
      ScoreSection.details,
      ScoreSection.annotations,
    };
    return {
      for (final e in parts.entries)
        if (repaged && onPages.contains(e.key) || !mine(e.key)) e.key: e.value,
    };
  }

  /// The track of [s] stays as it is while its pages change.
  void _keepsOldTurns(Score s) {
    _oldTurns.add(s.uid);
    _repaged.add(s.id);
  }

  /// [s] with its details as they were when this began, if the user edited
  /// them since: those stay ([_ScorePuts]).
  Score _before(Score s) {
    const details = ScoreSection.details;
    final had = _had[s.uid];
    if (had == null || had.edited[details] == s.edited[details]) return s;
    final now = scoreDetailsJson(s);
    return Score.fromJson({
      ...s.toJson()..removeWhere((k, _) => now.containsKey(k)),
      ...scoreDetailsJson(had),
    }).copyWith(
      edited: {...s.edited}
        ..remove(details)
        ..addAll({details: ?had.edited[details]}),
    );
  }

  /// When what [op] deletes was edited, by uid: the score and its pieces,
  /// or the whole book when that goes too.
  Map<String, String> _goingDates(TrashScore op, SidePlan plan) {
    final lib = Library.shared;
    final own = lib.scoreByUid(op.uid);
    final whole = plan.ops.any((o) => o is TrashScore && o.uid == own?.parent);
    final s = whole ? lib.parentOf(own!) ?? own : own;
    return {
      if (s != null)
        for (final x in [s, ...lib.itemsOf(s)]) x.uid: '${x.edited}',
    };
  }

  /// Whether the user edited what [op] deletes since this began, or added a
  /// piece to it: it stays then.
  Future<bool> _editedSince(TrashScore op, SidePlan plan) async {
    final lib = Library.shared;
    await _saveEdits([
      'midi',
      for (final uid in _goingDates(op, plan).keys)
        if (lib.scoreByUid(uid)?.id case final id?) ...[
          'marks/$id',
          'ink/$id',
          'practice/$id',
        ],
    ]);
    final had = _hadGoing[op.uid]!;
    return _goingDates(op, plan).entries.any(
      // Not what this sync changed.
      (e) => !_had.containsKey(e.key) && had[e.key] != e.value,
    );
  }
}
