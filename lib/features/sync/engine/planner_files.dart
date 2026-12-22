part of 'planner.dart';

/// Settling a document or a track whose file one side is missing (deleted
/// from its disk, or still to come from a backup). A missing file isn't an
/// edit: that side never takes the file from the one that has it.
extension on Planner {
  /// Whether [section] of a score both sides have ([a] here, [b] there) is
  /// to be settled here, by who has its file.
  bool _missesFile(SideScore a, SideScore b, ScoreSection section) {
    final va = a.sections[section];
    final vb = b.sections[section];
    final lacks = _lacksFile(section, va) || _lacksFile(section, vb);
    return switch (section) {
      ScoreSection.document => lacks && va?.data != null && vb?.data != null,
      // One side without a track took it off (or never had one).
      ScoreSection.audio when options.audio == AudioMode.transfer =>
        _isComing(a.uid, section) ||
            (_lacksFile(section, va) != _lacksFile(section, vb) &&
                va?.data != null &&
                vb?.data != null),
      _ => false,
    };
  }

  /// Files aren't sent and only one side has a track: the other never had
  /// its file (or took it off), which says nothing about the one that has.
  bool _ownTracks(SideScore a, SideScore b) =>
      options.audio == AudioMode.noTransfer && _hasTrack(a) != _hasTrack(b);

  static bool _hasTrack(SideScore s) =>
      s.sections[ScoreSection.audio]?.data is Map;

  /// A folder takes a track's settings all the same, for the devices that
  /// have the file too.
  bool _folderLacksTrack(SideScore a, SideScore b) =>
      thereIsFolder &&
      options.rule != MergeRule.alwaysOther &&
      _hasTrack(a) &&
      !_hasTrack(b);

  /// [v] names no file though it should. (Pieces show their score's PDF,
  /// and bundled scores have none of their own.)
  static bool _lacksFile(ScoreSection section, SectionValue? v) {
    final d = v?.data;
    if (d is! Map) return false;
    return section == ScoreSection.audio
        ? d['file'] == null
        : d['pdf'] == null && d['asset'] == null && d['item'] == null;
  }

  bool _isComing(String uid, ScoreSection section) =>
      here.isComing(uid, section) || there.isComing(uid, section);

  /// Whose document both sides get: the one that has the PDF. Null to leave
  /// both: neither has it, or one is still getting its own, which may be
  /// the newer.
  SyncSide? _documentWithFile(SideScore a, SideScore b) {
    const section = ScoreSection.document;
    if (_isComing(a.uid, section)) return null;
    final here = !_lacksFile(section, a.sections[section]);
    final there = !_lacksFile(section, b.sections[section]);
    if (here == there) return null;
    return here ? SyncSide.here : SyncSide.there;
  }

  /// Settles the track of [a] here and [b] there. The side missing the file
  /// gets the other's; whose settings (name, cues) win goes by the rule, as
  /// if both had it.
  Future<void> _trackWithFile(
    SideScore a,
    SideScore b,
    Map<SyncSide, Map<ScoreSection, SectionValue>> writes,
  ) async {
    const section = ScoreSection.audio;
    if (_isComing(a.uid, section)) return;
    final va = a.sections[section]!;
    final vb = b.sections[section]!;
    final whole = _lacksFile(section, va) ? SyncSide.there : SyncSide.here;
    final (x, y) = (va.data! as Map, vb.data! as Map);
    if (x['name'] != y['name'] || x['ms'] != y['ms']) {
      // Another track: only one of them can still be played.
      _write(a, b, section, whole, writes);
      return;
    }
    final file = (whole == SyncSide.here ? x : y)['file'];
    SectionValue filled(SectionValue v) => SectionValue(
      at: v.at,
      data: {...(v.data! as Map).cast<String, Object?>(), 'file': file},
    );
    final (here, there) = (filled(va), filled(vb));
    final winner = here.key == there.key
        ? whole
        : await _settle(a, section, here, there);
    if (winner == null) return;
    final from = winner == SyncSide.here ? here : there;
    for (final (side, own) in [(SyncSide.here, va), (SyncSide.there, vb)]) {
      if (!writable(side) || own.key == from.key) continue;
      writes[side]![section] = side == winner ? from : _outdating(from, own);
    }
  }
}
