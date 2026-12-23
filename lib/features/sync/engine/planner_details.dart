part of 'planner.dart';

/// Settling a score's details, piece by piece ([detailsPieces]).
extension on Planner {
  /// What the pieces of [section] of [a] here and [b] there were after the
  /// last sync.
  PieceWas _sectionWas(SideScore a, SideScore b, ScoreSection section) {
    (String, Pieces) now(SideScore s) => switch (s.sections[section]) {
      null => ('', const {}),
      final v => (v.shortKey, sectionPiecesOf(section, v)),
    };
    return piecesWere(
      _paired.contains(a.uid) ? null : memory?.scores[a.uid],
      section.name,
      now(a),
      now(b),
    );
  }

  /// Settles the details of [a] here and [b] there. The fields and marks,
  /// and the metronome and tuner, each go by the side that changed them
  /// since the last sync; asked about or mirrored, they go together. On
  /// different [pages], the marks go with the pages they're on.
  Future<void> _details(
    SideScore a,
    SideScore b,
    _Pages pages,
    Map<SyncSide, Map<ScoreSection, SectionValue>> writes,
  ) async {
    const section = ScoreSection.details;
    final (va, vb) = (a.sections[section], b.sections[section]);
    final (pa, pb) = (detailsPieces(va?.data), detailsPieces(vb?.data));
    final was = _sectionWas(a, b, section);
    final edited = _editedOne(a, b, section);
    bool differ(Iterable<String> names) => names.any((n) => pa[n] != pb[n]);
    Future<SyncSide?> settle(Iterable<String> names, SyncSide? changed) async =>
        differ(names)
        ? await _settle(a, section, va, vb, edited: changed ?? edited)
        : null;

    final body = ['fields', if (pages.same) 'marks'];
    final SyncSide? winner;
    final SyncSide? practice;
    if (_piecewise) {
      winner = await settle(body, Planner._onlyChangedIn(body, was, pa, pb));
      practice = await settle(const [
        'practice',
      ], Planner._pieceFrom('practice', was, pa, pb));
    } else {
      final all = [...body, 'practice'];
      winner = await settle(all, Planner._onlyChangedIn(all, was, pa, pb));
      practice = winner;
    }

    SectionValue? of(SyncSide s) => s == SyncSide.here ? va : vb;
    Map<String, Object?> dataOf(SyncSide s) =>
        ((of(s)?.data as Map?) ?? const {}).cast();
    for (final side in SyncSide.values) {
      if (!writable(side)) continue;
      final own = of(side);
      final from = winner ?? side;
      final marks = pages.same
          ? from
          : pages.held
          ? side
          : pages.from!;
      final played = practice ?? from;
      final data = {...dataOf(from)};
      if (marks != from) {
        data.remove('marks');
        if (dataOf(marks)['marks'] case final m?) data['marks'] = m;
      }
      if (played != from) {
        // In its own key: the fields may bring another.
        data['practice'] = practiceView(
          dataOf(played)['practice'],
          dataOf(played)['key'],
        );
      }
      if (pages.same
          ? samePieces(detailsPieces(data), side == SyncSide.here ? pa : pb)
          : contentKey(data) == contentKey(own?.data ?? const {})) {
        continue;
      }
      // Dated as the side it all comes from, else after both.
      final whole = {
        ?winner,
        ?practice,
        if (!pages.same && pa['marks'] != pb['marks']) marks,
      };
      final at = whole.length == 1 && whole.single != side
          ? of(whole.single)?.at
          : null;
      writes[side]![section] = _outdating(
        SectionValue(at: at ?? _after(va?.at, vb?.at), data: data),
        own,
      );
    }
  }
}
