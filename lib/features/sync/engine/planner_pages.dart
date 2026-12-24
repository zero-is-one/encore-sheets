part of 'planner.dart';

/// How the pages of a score both sides have compare. [same]: they show the
/// same ones. [from]: whose document both get. [held]: each side keeps its
/// own though they differ, so what was made for its pages stays with it.
typedef _Pages = ({bool same, SyncSide? from, bool held});

/// Settling which pages a score shows, before what's on them: bookmarks,
/// links, crops and markings belong to the document they were made on, and
/// go where it goes. A book and its pieces have one between them.
extension on Planner {
  /// Settles the document of a score both sides have ([a] here, [b] there).
  Future<_Pages> _settlePages(
    SideScore a,
    SideScore b,
    Map<SyncSide, Map<ScoreSection, SectionValue>> writes,
  ) async {
    const section = ScoreSection.document;
    // A score and an item aren't compared page for page.
    if (a.isItem != b.isItem) return (same: false, from: null, held: true);
    final alike = a.sections[section]?.key == b.sections[section]?.key;
    // A piece shows its book's pages: which ones goes with the book's PDF.
    if (a.isItem) {
      if (_moved[a.parent] ?? _moved[b.parent] case final book?) {
        if (!alike && !book.held) _write(a, b, section, book.from!, writes);
        return book;
      }
    }
    if (alike) return (same: true, from: null, held: false);
    final from = _missesFile(a, b, section)
        ? _documentWithFile(a, b)
        : await _settle(a, section, a.sections[section], b.sections[section]);
    final same = _samePages(a, b);
    final held =
        !same &&
        (from == null ||
            !writable(from.other) ||
            _leavesMarks(a, b, from.other));
    if (from != null && !held) _write(a, b, section, from, writes);
    final pages = (same: same, from: from, held: held);
    if (!same) _moved[a.uid] = pages;
    return pages;
  }

  /// Tells [plan] of the scores whose sides show different pages, and takes
  /// out of it what doesn't fit the pages a side keeps.
  void _holdPages() {
    if (_moved.isEmpty) return;
    for (final MapEntry(key: uid, value: pages) in _moved.entries) {
      final had = {
        for (final side in SyncSide.values)
          side: {
            uid: _snap(side).scores[uid]!,
            for (final s in _pieces[side]![uid] ?? const <SideScore>[])
              s.uid: s,
          },
      };
      final to = pages.held ? null : pages.from!.other;
      final held =
          to == null ||
          leavesPieces(uid, plan.of(to).ops, had[to]!, had[to.other]!);
      plan.otherPages[uid] = OtherPages(
        to: held ? null : to,
        had: had,
        lost: held ? const {} : _lostPages.intersection({...had[to]!.keys}),
      );
      if (!held) continue;
      if (to != null) _sayHeld(uid, to, had[to]!, had[to.other]!);
      for (final side in SyncSide.values) {
        final ops = plan.of(side).ops
          ..removeWhere(
            (o) =>
                o is TrashScore &&
                _lostPages.contains(o.uid) &&
                had[side]!.containsKey(o.uid),
          );
        holdPages(uid, ops, had[side]!);
      }
    }
    // Markings that go nowhere after all.
    for (final side in SyncSide.values) {
      plan.replacedInk[side]!.removeWhere((uid) => !_getsInk(side, uid));
    }
    plan.keptInk.removeWhere(
      (uid) => !SyncSide.values.any((s) => _getsInk(s, uid)),
    );
    dropUndone(plan);
  }

  /// Says that book [uid] stays as it is, and which of its pieces on [side]
  /// ([had]) that's for: the other side ([theirs]) hasn't got them.
  void _sayHeld(
    String uid,
    SyncSide side,
    Map<String, SideScore> had,
    Map<String, SideScore> theirs,
  ) {
    final titles = [
      for (final s in had.values)
        if (s.parent == uid && !theirs.containsKey(s.uid)) s.title,
    ]..sort();
    plan.log.add(
      SyncEvent(
        SyncEventKind.heldBook,
        name: had[uid]!.title,
        pieces: [...titles.take(3), if (titles.length > 3) '…'].join(', '),
        uid: uid,
        side: side,
      ),
    );
  }

  bool _getsInk(SyncSide side, String uid) => plan
      .of(side)
      .ops
      .any(
        (o) =>
            o is PutScore &&
            o.score.uid == uid &&
            o.sections.contains(ScoreSection.annotations),
      );

  /// Whether [side] can't get the other's PDF for score [a] here and [b]
  /// there because this sync leaves out what's marked on its own: that would
  /// stay on the old page numbers.
  bool _leavesMarks(SideScore a, SideScore b, SyncSide side) {
    if (a.isItem) return false;
    final theirs = _snap(side.other).scores;
    bool moves(SideScore s, {required bool ink}) =>
        marksWouldMove(s, theirs[s.uid], ink: ink);
    return [side == SyncSide.here ? a : b, ...?_pieces[side]![a.uid]].any(
      (s) =>
          !options.annotations && moves(s, ink: true) ||
          !options.details && moves(s, ink: false),
    );
  }

  /// The side that gets the other's [pages] keeps its own markings on [a]
  /// here or [b] there: if those wouldn't fit the pages, it keeps its own
  /// PDF too. Returns whether it does.
  bool _keepsPages(SideScore a, SideScore b, _Pages pages) {
    final uid = _moved.containsKey(a.parent) ? a.parent : a.uid;
    if (pages.same || uid == a.uid && a.isItem) return false;
    final (mine, theirs) = pages.from == SyncSide.there ? (a, b) : (b, a);
    if (!marksWouldMove(mine, theirs, ink: true)) return false;
    _moved[uid] = (same: false, from: pages.from, held: true);
    return true;
  }

  /// Whether [a] here and [b] there, whose documents aren't alike, show the
  /// same pages all the same: one is only missing its file.
  bool _samePages(SideScore a, SideScore b) {
    final va = a.sections[ScoreSection.document];
    final vb = b.sections[ScoreSection.document];
    if (a.isItem || va == null || vb == null) return false;
    if (_pagesOf(a) != _pagesOf(b)) return false;
    final lacks = _lacksFile(ScoreSection.document, va);
    if (lacks == _lacksFile(ScoreSection.document, vb)) return false;
    // Unchanged since the last sync where the file is, or changed at the
    // same moment, so by the same edit.
    final whole = lacks ? vb : va;
    return va.at == vb.at ||
        _was(a.uid, ScoreSection.document.name) == whole.shortKey;
  }

  int _pagesOf(SideScore s) {
    final pages = (s.sections[ScoreSection.document]?.data as Map?)?['pages'];
    return pages is int ? pages : 0;
  }
}
