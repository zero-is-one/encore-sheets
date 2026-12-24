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

  /// Files aren't sent and the sides have different recordings: each keeps
  /// its own, as the name, length and page turns of one don't fit the other.
  bool _otherRecordings(SideScore a, SideScore b) =>
      options.audio == AudioMode.noTransfer &&
      _hasTrack(a) &&
      _hasTrack(b) &&
      !_sameRecording(
        a.sections[ScoreSection.audio]!.data,
        b.sections[ScoreSection.audio]!.data,
      );

  /// Whether a folder that has only the settings of another recording than
  /// [a] here takes [a]'s: when those are the newer.
  Future<bool> _folderTakesTrack(SideScore a, SideScore b) async {
    const section = ScoreSection.audio;
    final (va, vb) = (a.sections[section]!, b.sections[section]!);
    if (!thereIsFolder || !_lacksFile(section, vb)) return false;
    // Nothing to ask: whatever the answer, this side keeps its own.
    if (options.rule.asks) return va.at.isAfter(vb.at);
    final winner = await _settle(
      a,
      section,
      _view(section, va),
      _view(section, vb),
    );
    return winner == SyncSide.here;
  }

  /// Whether the track of [winner] ([from]) can't go [into] the other side,
  /// a device without one: nobody has sent its file yet.
  bool _unplayable(SyncSide winner, SectionValue? from, SectionValue? into) =>
      options.audio == AudioMode.transfer &&
      !(thereIsFolder && winner == SyncSide.here) &&
      _lacksFile(ScoreSection.audio, from) &&
      into?.data is! Map;

  /// [v] names no file though it should. (Pieces show their score's PDF,
  /// and bundled scores have none of their own.)
  bool _lacksFile(ScoreSection section, SectionValue? v) {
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

  /// Whether tracks [a] and [b] are the same recording: by their files, or
  /// (a side doesn't tell which it has) their names and lengths.
  static bool _sameRecording(Object? a, Object? b) {
    if (a is! Map || b is! Map) return false;
    final (x, y) = (FileRef.inData(a, 'file'), FileRef.inData(b, 'file'));
    return x != null && y != null
        ? x.hash == y.hash
        : a['name'] == b['name'] && a['ms'] == b['ms'];
  }

  /// Settles the track of [a] here and [b] there and the page turns learned
  /// while it played, each by the side that changed it since the last sync.
  /// Those learned with another recording go with it.
  Future<void> _trackAndTurns(
    SideScore a,
    SideScore b,
    Map<SyncSide, Map<ScoreSection, SectionValue>> writes,
  ) async {
    const section = ScoreSection.audio;
    final va = _view(section, a.sections[section]);
    final vb = _view(section, b.sections[section]);
    final (pa, pb) = (trackPieces(va?.data), trackPieces(vb?.data));
    final whole = SyncMemory.partName(section, options.audio);
    final was = partsWere(
      _paired.contains(a.uid) ? null : memory?.scores[a.uid],
      SyncMemory.trackParts[whole]!,
      _was(a.uid, whole),
      (va?.shortKey ?? '', pa),
      (vb?.shortKey ?? '', pb),
    );
    final edited = _editedOne(a, b, section);
    Future<SyncSide?> settle(SyncSide? changed) =>
        _settle(a, section, va, vb, edited: changed ?? edited);
    final turnsAlike = pa['cues'] == pb['cues'];
    final track = pa['rest'] == pb['rest'] && !turnsAlike
        ? null
        : await settle(Planner._onlyChangedIn(const ['rest'], was, pa, pb));
    if (track != null &&
        (turnsAlike ||
            !_sameRecording(
              a.sections[section]?.data,
              b.sections[section]?.data,
            ))) {
      _write(a, b, section, track, writes);
      return;
    }
    final turns = (await settle(Planner._pieceFrom('cues', was, pa, pb)))!;
    if (track == null || track == turns) {
      _write(a, b, section, turns, writes);
      return;
    }
    Map<Object?, Object?> of(SyncSide s) =>
        (s == SyncSide.here ? a : b).sections[section]!.data! as Map;
    final both = SectionValue(
      at: _after(va?.at, vb?.at),
      data: {
        for (final e in of(track).entries)
          if (e.key != 'cues') e.key: e.value,
        'cues': ?of(turns)['cues'],
      },
    );
    for (final (side, s) in [(SyncSide.here, a), (SyncSide.there, b)]) {
      final own = s.sections[section];
      writes[side]![section] = _outdating(_keepFile(section, both, own), own);
    }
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
