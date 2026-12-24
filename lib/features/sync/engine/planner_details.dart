part of 'planner.dart';

/// Settling a score's details and libraries, piece by piece ([Pieces]).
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

  /// What each kind of mark on [a] here and [b] there was after the last
  /// sync; [was]: their other details.
  PieceWas _marksWere(SideScore a, SideScore b, PieceWas was) {
    (String, Pieces) now(SideScore s) {
      final data = s.sections[ScoreSection.details]?.data;
      return (detailsPieces(data)['marks'] ?? '', markPieces(data));
    }

    return partsWere(
      _paired.contains(a.uid) ? null : memory?.scores[a.uid],
      SyncMemory.markParts,
      was('marks'),
      now(a),
      now(b),
    );
  }

  /// Settles the details of [a] here and [b] there. The fields, each kind of
  /// mark ([markKind]), the values in each category, and the metronome and
  /// tuner each go by the side that changed them since the last sync; asked
  /// about or mirrored, they go together. On different [pages], the marks go
  /// with the pages they're on.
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

    final SyncSide? winner;
    final SyncSide? practice;
    final values = <String, SyncSide>{};
    final kinds = <String, SyncSide>{};
    final sorted = {
      ...pa.keys,
      ...pb.keys,
    }.where((n) => n.startsWith(categoryValuesPiece));
    if (_piecewise) {
      const fields = ['fields'];
      winner = await settle(
        fields,
        Planner._onlyChangedIn(fields, was, pa, pb),
      );
      if (pages.same) {
        final marksWere = _marksWere(a, b, was);
        final (ma, mb) = (markPieces(va?.data), markPieces(vb?.data));
        for (final kind in {...ma.keys, ...mb.keys}) {
          if (ma[kind] == mb[kind]) continue;
          final changed = Planner._pieceFrom(kind, marksWere, ma, mb);
          final from = await _settle(
            a,
            section,
            va,
            vb,
            edited: changed ?? edited,
          );
          if (from != null) kinds[kind] = from;
        }
      }
      practice = await settle(const [
        'practice',
      ], Planner._pieceFrom('practice', was, pa, pb));
      for (final n in sorted) {
        final uid = n.substring(categoryValuesPiece.length);
        // Deleting a category that comes back cleared them.
        final cleared = SyncSide.values
            .where(
              (s) =>
                  (s == SyncSide.here ? pa : pb)[n] == null &&
                  _categoriesBack[s]!.contains(uid),
            )
            .firstOrNull;
        final from = await settle([
          n,
        ], cleared?.other ?? Planner._pieceFrom(n, was, pa, pb));
        if (from != null) values[uid] = from;
      }
    } else {
      final all = ['fields', if (pages.same) 'marks', 'practice', ...sorted];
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
      final whose = kinds.values.toSet();
      final marks = pages.same
          // The pages' zooms come along when they're all of one side.
          ? (whose.length == 1 ? whose.single : from)
          : pages.held
          ? side
          : pages.from!;
      final played = practice ?? from;
      final data = {...dataOf(from)};
      if (marks != from) {
        data.remove('marks');
        if (dataOf(marks)['marks'] case final m?) data['marks'] = m;
      }
      if (whose.length > 1) {
        Map<Object?, Object?> marksOn(SyncSide s) =>
            (dataOf(s)['marks'] as Map?) ?? const {};
        data['marks'] = {
          for (final e in marksOn(marks).entries)
            if (!kinds.containsKey(markKind('${e.key}'))) e.key: e.value,
          for (final MapEntry(key: kind, value: of) in kinds.entries)
            for (final e in marksOn(of).entries)
              if (markKind('${e.key}') == kind) e.key: e.value,
        };
      }
      if (played != from) {
        // In its own key: the fields may bring another.
        data['practice'] = practiceView(
          dataOf(played)['practice'],
          dataOf(played)['key'],
        );
      }
      if (values.isNotEmpty) {
        final categories = categoryValuesIn(data);
        for (final MapEntry(key: uid, value: from) in values.entries) {
          categories.remove(uid);
          if (categoryValuesIn(dataOf(from))[uid] case final v?) {
            categories[uid] = v;
          }
        }
        data.remove('categories');
        if (categories.isNotEmpty) data['categories'] = categories;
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
        ...values.values,
        ...kinds.values,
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

  /// Settles which libraries score [a] here and [b] there is in: all either
  /// is in, but for those it was taken out of since the last sync (not by
  /// deleting one that comes back).
  void _scoreLibraries(
    SideScore a,
    SideScore b,
    Map<SyncSide, Map<ScoreSection, SectionValue>> writes,
  ) {
    const section = ScoreSection.groups;
    final (va, vb) = (a.sections[section], b.sections[section]);
    final (la, lb) = (librariesIn(va?.data), librariesIn(vb?.data));
    final was = _sectionWas(a, b, section);
    bool same(Set<String> x, Set<String> y) =>
        x.length == y.length && x.containsAll(y);
    if (same(la, lb)) return;
    final merged = {
      for (final uid in la.union(lb))
        if (la.contains(uid) == lb.contains(uid) ||
            (was(uid) ?? '').isEmpty ||
            _librariesBack[la.contains(uid) ? SyncSide.there : SyncSide.here]!
                .contains(uid))
          uid,
    };
    // A side that never said any didn't take it out of the last one.
    if (merged.isEmpty && (va == null || vb == null)) return;
    for (final (side, own, mine, other, theirs) in [
      (SyncSide.here, va, la, vb, lb),
      (SyncSide.there, vb, lb, va, la),
    ]) {
      if (same(mine, merged)) continue;
      writes[side]![section] = _outdating(
        SectionValue(
          at: same(theirs, merged) && other != null
              ? other.at
              : _after(va?.at, vb?.at),
          data: {'libraries': merged.toList()..sort()},
        ),
        own,
      );
    }
  }
}
