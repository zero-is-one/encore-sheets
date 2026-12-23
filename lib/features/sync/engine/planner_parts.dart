part of 'planner.dart';

/// Settling the parts of a score both sides have.
extension on Planner {
  /// [v] as compared: without its audio file when files aren't sent (each
  /// device keeps its own).
  SectionValue? _view(ScoreSection s, SectionValue? v) =>
      v == null ||
          s != ScoreSection.audio ||
          options.audio != AudioMode.noTransfer
      ? v
      : audioWithoutFile(v);

  static String _keyOf(SectionValue? v) => v == null || v.isEmpty ? '' : v.key;

  /// Settles each compared part of a score both sides have.
  Future<void> _both(SideScore a, SideScore b) async {
    if (options.rule == MergeRule.onlyNew) return;
    final writes = {
      for (final s in SyncSide.values) s: <ScoreSection, SectionValue>{},
    };
    // Whose PDF both sides get, when theirs differ.
    SyncSide? pdfFrom;
    // A side keeps its document though the other's is different.
    var pdfHeld = false;
    for (final section in comparedSections(options)) {
      // A score and an item aren't compared page for page.
      if (section == ScoreSection.document && a.isItem != b.isItem) continue;
      final va = _view(section, a.sections[section]);
      final vb = _view(section, b.sections[section]);
      // A part one side lacks counts as empty.
      if (_keyOf(va) == _keyOf(vb)) continue;
      if (section == ScoreSection.audio && _ownTracks(a, b)) {
        if (_folderLacksTrack(a, b)) {
          _write(a, b, section, SyncSide.here, writes);
        }
        continue;
      }
      if (_missesFile(a, b, section)) {
        if (section == ScoreSection.document) {
          pdfFrom = _documentWithFile(a, b);
          pdfHeld = pdfFrom == null || !writable(pdfFrom.other);
          if (pdfFrom case final winner?) _write(a, b, section, winner, writes);
        } else {
          await _trackWithFile(a, b, writes);
        }
        continue;
      }
      final ink = section == ScoreSection.annotations;
      if (ink && sameInk(va, vb)) continue;
      // Made for the pages of a PDF this sync can't bring.
      if (ink && pdfHeld && !_linedUp(a, b)) continue;
      if (ink &&
          options.rule == MergeRule.newest &&
          options.direction == SyncDirection.twoWay) {
        _mergeInk(a, b, pdfFrom, writes);
        continue;
      }
      final winner = await _settle(
        a,
        section,
        va,
        vb,
        edited: _editedOne(a, b, section),
      );
      if (section == ScoreSection.document) pdfFrom = winner;
      if (winner == null) continue;
      _write(a, b, section, winner, writes);
    }
    _writeParts(a, b, writes);
  }

  /// Which side's [section] of [score] wins: [va] here or [vb] there.
  /// [edited]: see [_editedOne].
  Future<SyncSide?> _settle(
    SideScore score,
    ScoreSection section,
    SectionValue? va,
    SectionValue? vb, {
    SyncSide? edited,
  }) => _decide(
    MergeQuestion(
      kind: QuestionKind.section,
      uid: score.uid,
      title: score.title,
      section: section,
      here: va,
      there: vb,
      hereAt: va?.at,
      thereAt: vb?.at,
    ),
    changed:
        edited ??
        (section == ScoreSection.annotations
            ? _onlyInkChanged(score.uid, va, vb)
            : Planner._onlyChanged(
                _was(score.uid, SyncMemory.partName(section, options.audio)),
                va?.shortKey ?? '',
                vb?.shortKey ?? '',
              )),
  );

  /// Writes the [winner]'s [section] over the other side's, if that may
  /// change.
  void _write(
    SideScore a,
    SideScore b,
    ScoreSection section,
    SyncSide winner,
    Map<SyncSide, Map<ScoreSection, SectionValue>> writes,
  ) {
    if (!writable(winner.other)) return;
    final from = (winner == SyncSide.here ? a : b).sections[section];
    final into = (winner == SyncSide.here ? b : a).sections[section];
    if (section == ScoreSection.annotations &&
        !options.rule.asks &&
        losesNewerInk(into, from, _inkWas(a.uid))) {
      plan.replacedInk[winner.other]!.add(a.uid);
    }
    writes[winner.other]![section] = _signed(
      winner.other,
      section,
      _outdating(_keepFile(section, from, into), into),
    );
  }

  void _writeParts(
    SideScore a,
    SideScore b,
    Map<SyncSide, Map<ScoreSection, SectionValue>> writes,
  ) {
    for (final MapEntry(key: side, value: parts) in writes.entries) {
      if (parts.isEmpty) continue;
      final target = side == SyncSide.here ? a : b;
      final source = side == SyncSide.here ? b : a;
      final title = parts.containsKey(ScoreSection.details)
          ? source.title
          : target.title;
      plan
          .of(side)
          .ops
          .add(
            PutScore(
              SideScore(
                uid: a.uid,
                title: title,
                parent: source.parent,
                sections: parts,
              ),
              isNew: false,
            ),
          );
      for (final lane in parts.keys.map(laneOf).toSet()) {
        _log(
          SyncEventKind.updating,
          name: title,
          uid: a.uid,
          side: side,
          lane: lane,
        );
      }
    }
  }

  /// The one side that changed any of the ink since the last sync.
  SyncSide? _onlyInkChanged(String uid, SectionValue? a, SectionValue? b) {
    final was = _inkWas(uid);
    final keys = {...?a?.inkKeys.keys, ...?b?.inkKeys.keys};
    bool changed(SectionValue? v) =>
        keys.any((k) => was(k) == null || (v?.inkKeys[k] ?? '') != was(k));
    final (here, there) = (changed(a), changed(b));
    return here == there ? null : (here ? SyncSide.here : SyncSide.there);
  }

  /// Merges the annotations of [a] here and [b] there, and writes the
  /// result to each side that hasn't got it. [pdfFrom]: whose PDF both
  /// sides get, if theirs differ.
  void _mergeInk(
    SideScore a,
    SideScore b,
    SyncSide? pdfFrom,
    Map<SyncSide, Map<ScoreSection, SectionValue>> writes,
  ) {
    const section = ScoreSection.annotations;
    final (va, vb) = (a.sections[section], b.sections[section]);
    InkMerge merge(SyncSide? shown) => InkMerge(
      uid: a.uid,
      here: (value: va, name: hereName, shared: here.layers.keys.toSet()),
      there: (value: vb, name: thereName, shared: there.layers.keys.toSet()),
      was: _inkWas(a.uid),
      now: now,
      edited: _editedOne(a, b, section),
      shown: shown,
      pages: _pagesOf(shown == SyncSide.there ? b : a),
    );
    var m = merge(null);
    // Pages that don't line up aren't merged: the ink made on the PDF both
    // sides get is the one that shows.
    if (!_linedUp(a, b)) m = merge(pdfFrom ?? m.newer);
    final merged = m.run();
    if (merged.kept) plan.keptInk.add(a.uid);
    if (merged.byClock) plan.byClock.add((lane: Lane.annotations, uid: a.uid));
    final content = SectionValue(at: DateTime.utc(1970), data: merged.data);
    final same = {
      for (final (side, v) in [(SyncSide.here, va), (SyncSide.there, vb)])
        if (sameInk(v, content)) side: v,
    };
    // Dated as the side that has it already, else after both.
    final at = same.values.nonNulls.firstOrNull?.at ?? _after(va?.at, vb?.at);
    for (final (side, v) in [(SyncSide.here, va), (SyncSide.there, vb)]) {
      if (same.containsKey(side)) continue;
      writes[side]![section] = _signed(
        side,
        section,
        _outdating(
          SectionValue(at: at, data: merged.data, by: same[side.other]?.by),
          v,
        ),
      );
    }
  }

  static int _pagesOf(SideScore s) {
    final pages = (s.sections[ScoreSection.document]?.data as Map?)?['pages'];
    return pages is int ? pages : 0;
  }

  /// Whether page 3 here is page 3 there: both show as many pages, and an
  /// item the same ones of its score. (A PDF swapped for another with as
  /// many pages, such as a better scan, still lines up.)
  static bool _linedUp(SideScore a, SideScore b) {
    Object? range(SideScore s) {
      final d = s.sections[ScoreSection.document]?.data;
      final item = d is Map ? d['item'] : null;
      return item is Map ? (item['from'], item['to']) : null;
    }

    return _pagesOf(a) == _pagesOf(b) && range(a) == range(b);
  }

  /// [v] as written over [old] in the "newest" rule: dated after it, even
  /// when the clocks say otherwise, so no device that goes by the dates
  /// brings [old] back.
  SectionValue _outdating(SectionValue v, SectionValue? old) {
    if (options.rule != MergeRule.newest ||
        old == null ||
        v.at.isAfter(old.at)) {
      return v;
    }
    return SectionValue(
      at: _after(old.at, null),
      data: v.data,
      key: v.key,
      by: v.by,
    );
  }

  /// [v] as written to [side]: annotations that go to the other side say
  /// which device they came from.
  SectionValue _signed(SyncSide side, ScoreSection section, SectionValue v) =>
      section != ScoreSection.annotations ||
          side == SyncSide.here ||
          v.by != null ||
          v.isEmpty ||
          hereName.isEmpty
      ? v
      : SectionValue(at: v.at, data: v.data, key: v.key, by: hereName);

  /// The winning [from] as written over [into]: with audio files not sent,
  /// the target keeps its own file. An empty part is written as empty.
  SectionValue _keepFile(
    ScoreSection section,
    SectionValue? from,
    SectionValue? into,
  ) {
    final v = from ?? SectionValue(at: now.toUtc(), data: null);
    if (section != ScoreSection.audio ||
        options.audio != AudioMode.noTransfer ||
        v.data is! Map) {
      return v;
    }
    final data = {...(v.data! as Map).cast<String, Object?>()}..remove('file');
    if ((into?.data as Map?)?['file'] case final Object f) data['file'] = f;
    return SectionValue(at: v.at, data: data);
  }
}

/// Just after the later of [a] and [b].
DateTime _after(DateTime? a, DateTime? b) {
  final x = a ?? DateTime.utc(1970);
  final y = b ?? DateTime.utc(1970);
  return (x.isAfter(y) ? x : y).add(const Duration(milliseconds: 1));
}
