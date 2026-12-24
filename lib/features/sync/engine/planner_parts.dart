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

  /// [v]'s content as compared: nothing, and being in no library, are ''.
  static String _keyOf(SectionValue? v) => switch (v?.data) {
    null || {'libraries': []} => '',
    _ => v!.key,
  };

  /// Settles each compared part of a score both sides have.
  Future<void> _both(SideScore a, SideScore b) async {
    if (options.rule == MergeRule.onlyNew) {
      // New pieces are for the pages their book has where they are.
      const document = ScoreSection.document;
      if (!a.isItem &&
          a.sections[document]?.key != b.sections[document]?.key &&
          !_samePages(a, b)) {
        _moved[a.uid] = (same: false, from: null, held: true);
      }
      return;
    }
    final writes = {
      for (final s in SyncSide.values) s: <ScoreSection, SectionValue>{},
    };
    final pages = await _settlePages(a, b, writes);
    for (final section in comparedSections(options)) {
      if (section == ScoreSection.document) continue;
      if (section == ScoreSection.details) {
        await _details(a, b, pages, writes);
        continue;
      }
      if (section == ScoreSection.groups && _piecewise) {
        _scoreLibraries(a, b, writes);
        continue;
      }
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
      if (section == ScoreSection.audio && _otherRecordings(a, b)) {
        if (await _folderTakesTrack(a, b)) {
          _write(a, b, section, SyncSide.here, writes);
        }
        continue;
      }
      if (_missesFile(a, b, section)) {
        await _trackWithFile(a, b, writes);
        continue;
      }
      if (section == ScoreSection.audio && _piecewise) {
        await _trackAndTurns(a, b, writes);
        continue;
      }
      final ink = section == ScoreSection.annotations;
      if (ink && sameInk(va, vb)) continue;
      // Made for pages the other side doesn't get.
      if (ink && pages.held) continue;
      if (ink &&
          options.rule == MergeRule.newest &&
          options.direction == SyncDirection.twoWay) {
        _mergeInk(a, b, pages, writes);
        continue;
      }
      final winner = await _settle(
        a,
        section,
        va,
        vb,
        edited: _editedOne(a, b, section),
      );
      if (ink && winner != pages.from && _keepsPages(a, b, pages)) continue;
      if (winner == null) continue;
      _write(a, b, section, winner, writes);
    }
    if (options.audio != AudioMode.ignore) _cuesWithPages(a, b, pages, writes);
    _writeParts(a, b, writes);
  }

  /// On different [pages], the track's page turns go with the pages they
  /// turn to: each side gets those made for the PDF it gets, whoever's track
  /// it is. None are known for another track.
  void _cuesWithPages(
    SideScore a,
    SideScore b,
    _Pages pages,
    Map<SyncSide, Map<ScoreSection, SectionValue>> writes,
  ) {
    if (pages.same || pages.held) return;
    const section = ScoreSection.audio;
    final (va, vb) = (a.sections[section], b.sections[section]);
    final on = pages.from == SyncSide.here ? va : vb;
    String cues(SectionValue? v) =>
        contentKey((v?.data as Map?)?['cues'] ?? const <Object?>[]);
    for (final (side, own) in [(SyncSide.here, va), (SyncSide.there, vb)]) {
      if (!writable(side)) continue;
      final got = writes[side]![section] ?? own;
      final w = partOnPages(section, got, on);
      if (w == null || cues(w) == cues(got)) continue;
      // Said when there are none, or a device keeps its own.
      final v = SectionValue(
        at: w.at,
        data: {'cues': const <Object?>[], ...w.data! as Map},
      );
      if (v.key == own?.key) {
        writes[side]!.remove(section);
      } else {
        writes[side]![section] = _outdating(
          SectionValue(
            at: v.key == on?.key ? on!.at : _after(va?.at, vb?.at),
            data: v.data,
          ),
          own,
        );
      }
    }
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
    if (section == ScoreSection.audio && _unplayable(winner, from, into)) {
      return;
    }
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
      final title = switch (parts[ScoreSection.details]) {
        SectionValue(data: {'title': final String title}) => title,
        null => target.title,
        _ => source.title,
      };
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
  /// result to each side that hasn't got it.
  void _mergeInk(
    SideScore a,
    SideScore b,
    _Pages pages,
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
    // Page 3 of another PDF may be other music, however alike the two are
    // (a better scan too): the ink made on the one both sides get shows.
    final merged = merge(pages.same ? null : pages.from).run();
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
