part of 'planner.dart';

/// A score as one side has it (or in its Trash: not [live]), taken apart.
class _Copy {
  _Copy(this.score, this.pages, {required this.live});

  final SideScore score;
  final PageLayout pages;
  final bool live;

  late final Held held = (
    items: itemsOf(score, pages),
    records: score.records!,
  );
}

/// A score both sides may have, being settled.
class _Work {
  _Work(this.uid, this.isPiece);

  final String uid;
  final bool isPiece;

  /// As each side has it.
  final Map<SyncSide, _Copy> own = {};

  /// [own], but naming pages as the other side does, where the two have
  /// different PDFs that know nothing of each other: page 3 is page 3.
  final Map<SyncSide, _Copy> read = {};

  /// When a side that hasn't got it deleted it, a piece also with its book.
  final Map<SyncSide, DateTime> goneAt = {};

  /// When it was deleted there itself.
  final Map<SyncSide, DateTime> goneItself = {};

  /// What it is now, of both, and on which pages.
  late Held merged;
  late PageLayout pages;

  /// What becomes of it, for a side alone in having it.
  ({bool give, DateTime? delete}) fate = (give: false, delete: null);

  /// None of its pages is left.
  bool lost = false;

  /// It was only deleted with its pages, and those are back.
  bool pagesBack = false;

  /// What the side that has it in its Trash says of it then: nothing of
  /// its pages.
  ({SyncSide side, Held held})? trashed;

  /// Bookmarks and a piece's range (items by name) that only lost some of
  /// their pages, which are back: all their pages.
  final Map<String, List<Object?>> regained = {};

  /// Those of a book.
  final List<_Work> pieces = [];

  SideScore get any => own.values.first.score;
  String get title => (own[SyncSide.here] ?? own[SyncSide.there]!).score.title;

  bool live(SyncSide side) => own[side]?.live ?? false;

  /// The side that has it when only one does.
  SyncSide? get only => live(SyncSide.here) == live(SyncSide.there)
      ? null
      : live(SyncSide.here)
      ? SyncSide.here
      : SyncSide.there;

  /// When it last changed, on [side].
  int aliveAt(SyncSide side) => latestOf(own[side]!.score.records!);
}

/// Settling scores: a book and its pieces together, as they show the same
/// pages.
extension on Planner {
  void _scores() {
    final uids = {...here.scores.keys, ...there.scores.keys}.toList()
      ..sort((a, b) => _titleOf(a).compareTo(_titleOf(b)));
    SideScore of(String uid) => (here.scores[uid] ?? there.scores[uid])!;
    final pieces = <String, List<String>>{};
    for (final uid in uids) {
      if (of(uid).isItem) (pieces[of(uid).parent] ??= []).add(uid);
    }
    for (final uid in uids) {
      _log(SyncEventKind.comparing, name: of(uid).title);
      if (!of(uid).isItem) _book(uid, pieces.remove(uid) ?? const []);
    }
    _deletedByThemselves();
    // Listed by title all the same, a book before its pieces.
    final place = {for (final (i, uid) in uids.indexed) uid: i};
    int placeOf(SyncOp o) => switch (o) {
      PutScore(:final score) => place[score.uid] ?? -1,
      TrashScore(:final uid) => place[uid] ?? -1,
      _ => -1,
    };
    for (final side in SyncSide.values) {
      mergeSort(
        plan.of(side).ops,
        compare: (a, b) => placeOf(a).compareTo(placeOf(b)),
      );
    }
  }

  /// A piece both sides deleted, one by itself and the other with its book,
  /// was deleted by itself: it stays that if the book comes back.
  void _deletedByThemselves() {
    if (_source != null || !options.delete) return;
    for (final uid in here.goneScores.keys) {
      final parent = here.bookOf[uid] ?? there.bookOf[uid];
      if (parent == null || !there.goneScores.containsKey(uid)) continue;
      bool itself(SyncSide side) =>
          _snap(side).goneScores[uid] != _snap(side).goneScores[parent];
      for (final side in SyncSide.values) {
        if (!itself(side.other) || itself(side) || !writable(side)) continue;
        final at = _snap(side.other).goneScores[uid]!;
        final last = {...?_snap(side).trashed[uid]?.records}
          ..remove(existsItem);
        // Not if it was changed since.
        if (latestOf(last) < millisOf(at)) plan.of(side).deleted[uid] = at;
      }
    }
  }

  String _titleOf(String uid) =>
      (here.scores[uid] ?? there.scores[uid])?.title.toLowerCase() ?? '';

  _Work _work(String uid, {String? book}) {
    final w = _Work(uid, book != null);
    for (final side in SyncSide.values) {
      final snap = _snap(side);
      final live = snap.scores[uid];
      final s = live ?? snap.trashed[uid];
      // A score and an item aren't compared.
      if (s != null && s.isItem == (book != null)) {
        w.own[side] = _Copy(s, layoutOf(s, _known[side]!), live: live != null);
      }
      if (live != null) continue;
      final gone = snap.goneScores[uid];
      if (gone != null) w.goneItself[side] = gone;
      final withBook = book == null || snap.scores.containsKey(book)
          ? null
          : snap.goneScores[book];
      final at = [gone, withBook].nonNulls;
      if (at.isEmpty) continue;
      w.goneAt[side] = at.reduce((a, b) => a.isAfter(b) ? a : b);
    }
    w.read.addAll(w.own);
    return w;
  }

  /// Settles book [uid] and its [pieces].
  void _book(String uid, List<String> pieces) {
    final book = _work(uid);
    final all = [book, for (final p in pieces) _work(p, book: uid)];
    book.pieces.addAll(all.skip(1));
    if (book.own.length == 2) {
      _nameAlike(all);
      _bringBack(all);
    }
    for (final w in all) {
      if (w.own.isEmpty) continue;
      _mergeScore(w, book);
    }
    _settleFates(all);
    _ownPieces(all);
    final sides = {
      for (final side in SyncSide.values) side: _keepsPages(side, all),
    };
    for (final w in all) {
      for (final side in SyncSide.values) {
        _scoreOn(side, w, book, held: sides[side]!);
      }
    }
  }

  /// Has the two sides name the pages of a book alike where nothing says
  /// which are the same: by their number.
  void _nameAlike(List<_Work> all) {
    final book = all.first;
    final (a, b) = (book.own[SyncSide.here]!, book.own[SyncSide.there]!);
    if (a.pages.ids.any(b.pages.has)) return;
    // Two edits of one PDF that left no page in common.
    Set<String> known(_Copy c) {
      final r = c.held.records[docItem]!;
      return {r.fp, for (final p in r.over) p.fp};
    }

    if (known(a).intersection(known(b)).isNotEmpty) return;
    final from = _documentFrom(book);
    // Each keeps its own.
    if (from == null) return;
    final names = book.own[from]!.pages.ids;
    final other = from.other;
    final had = book.own[other]!.pages.ids;
    final ids = [
      for (final (i, id) in had.indexed) i < names.length ? names[i] : id,
    ];
    final to = {for (final (i, id) in had.indexed) id: ids[i]};
    // Marks named after what's in them are found by their place; a page or
    // ink that's gone by its page.
    String name(String n) {
      final cut = n.lastIndexOf('/');
      final page = to[n.substring(cut + 1)];
      return page == null ? n : '${n.substring(0, cut + 1)}$page';
    }

    for (final w in all) {
      final own = w.own[other];
      if (own == null) continue;
      final pages = PageLayout(ids, from: own.pages.from);
      w.read[other] = _Copy(
        own.score.copyWith(
          records: renamed(
            itemsOf(own.score, own.pages),
            itemsOf(own.score, pages),
            own.score.records!,
            name,
          ),
        ),
        pages,
        live: own.live,
      );
    }
  }

  /// What a side only lost with its pages isn't deleted when the other
  /// side's PDF is taken, which has them: its marks and pieces come back as
  /// that side has them, and a bookmark or piece that only lost some of its
  /// pages gets those back.
  void _bringBack(List<_Work> all) {
    final book = all.first;
    final from = _source == null ? _documentFrom(book) : null;
    if (from == null) return;
    final other = from.other;
    final pages = book.read[other]!.pages;
    if (book.read[from]!.pages.ids.every(pages.has)) return;
    for (final w in all) {
      final (kept, own) = (w.read[from], w.read[other]);
      if (kept == null || !kept.live) continue;
      final items = kept.held.items;
      if (w.isPiece && !w.live(other)) {
        final of = (items[rangeItem] as Map?)?['pages'] as List?;
        w.pagesBack = pages.find([...?of?.cast<String>()]) == null;
        if (!w.pagesBack) continue;
        // What's in the Trash says nothing of the pages it was on.
        w.own.remove(other);
        if (w.read.remove(other)?.held case final gone?) {
          bool told(String name, _) =>
              name != existsItem &&
              (!_onPages(name) ||
                  // A practice note about the whole piece.
                  name.startsWith('m/notes/') &&
                      gone.items[name] is Map &&
                      (gone.items[name]! as Map)['page'] == null);
          w.trashed = (
            side: other,
            held: (
              items: Map.of(gone.items)..removeWhere((k, v) => !told(k, v)),
              records: Map.of(gone.records)..removeWhere((k, v) => !told(k, v)),
            ),
          );
        }
        continue;
      }
      if (own == null) continue;
      final there = onPages(items, own.pages);
      for (final MapEntry(key: name, :value) in items.entries) {
        final left = name == rangeItem
            ? rangeOn(value! as Map, pages)
            : there[name];
        if (left == null || identical(left, value)) continue;
        // Its color or name may have changed since, but not its pages.
        final now = own.held.items[name];
        if (now is Map &&
            listEquals(now['pages'] as List?, (left as Map)['pages'] as List)) {
          w.regained[name] = (value! as Map)['pages'] as List;
        }
      }
      final records = {...own.score.records!}
        ..removeWhere(
          (name, r) =>
              r.gone && items.containsKey(name) && !there.containsKey(name),
        );
      if (records.length == own.score.records!.length) continue;
      w.read[other] = _Copy(
        own.score.copyWith(records: records),
        own.pages,
        live: own.live,
      );
    }
  }

  /// Whose PDF both sides get: the one that has the file, then as any item.
  /// Null to leave both: neither has it, or one is still getting its own.
  SyncSide? _documentFrom(_Work book) {
    final (a, b) = (book.own[SyncSide.here], book.own[SyncSide.there]);
    if (a == null) return SyncSide.there;
    if (b == null) return SyncSide.here;
    final (x, y) = (a.held.records[docItem]!, b.held.records[docItem]!);
    final (noA, noB) = (
      lacksFile(a.held.items[docItem]),
      lacksFile(b.held.items[docItem]),
    );
    if (x.fp == y.fp) {
      return _source ?? (noA && !noB ? SyncSide.there : SyncSide.here);
    }
    if (noA && noB || _coming(book.uid, ScoreSection.document)) return null;
    if (noA || noB) {
      final from = noA ? SyncSide.there : SyncSide.here;
      return _source == from.other && !_sameByDate(book) ? null : from;
    }
    return _choose(x, y).first ? SyncSide.here : SyncSide.there;
  }

  /// Whether the two sides have the same PDF though one is missing it and
  /// can't tell which it was (a snapshot from before the first sync): it
  /// was last changed at the same moment.
  static bool _sameByDate(_Work book) {
    SectionValue doc(SyncSide side) =>
        book.own[side]!.score.sections[ScoreSection.document]!;
    final (a, b) = (doc(SyncSide.here), doc(SyncSide.there));
    final (x, y) = (a.data! as Map, b.data! as Map);
    return documentHash(x).isEmpty != documentHash(y).isEmpty &&
        x['pages'] == y['pages'] &&
        a.at.isAtSameMomentAs(b.at);
  }

  /// Settles whether a score only one side has goes to the other one, or is
  /// deleted. A book stays while a piece of it does.
  void _settleFates(List<_Work> all) {
    final book = all.first;
    for (final w in all.skip(1)) {
      if (w.only case final side?) {
        w.fate = _fate(
          side,
          w.aliveAt(side),
          w.pagesBack ? null : w.goneAt[side.other],
        );
        _byClock(w, side);
      }
    }
    final side = book.only;
    if (side == null) return;
    final goneAt = book.goneAt[side.other];
    var alive = book.aliveAt(side);
    book.fate = _fate(side, alive, goneAt);
    if (!book.fate.give && _source == null) {
      final dies = book.fate.delete != null;
      for (final w in all.skip(1)) {
        if (w.only == side && w.fate.give) {
          alive = max(alive, w.aliveAt(side));
        }
      }
      book.fate = _fate(side, alive, goneAt);
      if (dies && book.fate.delete == null) {
        _log(SyncEventKind.keptParent, name: book.title, side: side);
      }
    }
    _byClock(book, side);
    if (book.fate.delete != null) return;
    for (final w in all.skip(1)) {
      if (w.only != side) continue;
      // Deleted in one go with its book, it comes back with it.
      final itself = w.pagesBack ? null : w.goneItself[side.other];
      w.fate = _fate(
        side,
        w.aliveAt(side),
        itself == book.goneItself[side.other] ? null : itself,
      );
    }
  }

  void _byClock(_Work w, SyncSide side) {
    final goneAt = w.goneAt[side.other];
    if (goneAt != null &&
        _source == null &&
        w.aliveAt(side) > millisOf(goneAt)) {
      plan.byClock.add((lane: Lane.trash, uid: w.uid));
    }
  }

  /// Whether [w] is on [side] after this sync, which keeps its pages if
  /// [held].
  bool _stays(SyncSide side, _Work w, _Work book, {bool held = false}) {
    if (w.own.isEmpty) return false;
    if (w.live(side)) {
      final goes = w.lost && !held || w.only == side && w.fate.delete != null;
      return !goes ||
          !_mayTrash(side, w) ||
          w.pieces.any((p) => p.live(side) && _stays(side, p, w, held: held));
    }
    return _given(side, w) &&
        !_noFile(side, w) &&
        (!w.isPiece ||
            _stays(side, book, book) &&
                (!held || w.own[side] != null || _on(side, w, book) != null));
  }

  /// Whether [side], which hasn't got [w], is to get it from the other one.
  bool _given(SyncSide side, _Work w) =>
      w.live(side.other) &&
      !w.lost &&
      w.fate.give &&
      writable(side) &&
      !_left(side, Lane.newScores, w.uid);

  /// Whether [w] can't go to device [side], as nobody has its PDF. A folder
  /// takes it without.
  bool _noFile(SyncSide side, _Work w) =>
      !w.isPiece &&
      w.own[side] == null &&
      lacksFile(w.merged.items[docItem]) &&
      !(side == SyncSide.there && thereIsFolder);

  /// The page piece [w], new to [side], starts on there, in the pages that
  /// side has; null when it hasn't got them.
  int? _on(SyncSide side, _Work w, _Work book) {
    final of = (w.merged.items[rangeItem] as Map?)?['pages'] as List?;
    return book.own[side]?.pages.find([...?of?.cast<String>()])?.start;
  }

  bool _mayTrash(SyncSide side, _Work w) =>
      writable(side) && options.delete && !_left(side, Lane.trash, w.uid);

  /// The bookmarks a book's pieces were made from say what the pieces do:
  /// their titles and pages.
  void _ownPieces(List<_Work> all) {
    final book = all.first;
    if (book.own.isEmpty) return;
    final (:items, :records) = book.merged;
    for (final w in all.skip(1)) {
      if (w.own.isEmpty || w.lost) continue;
      if (!SyncSide.values.any((s) => _stays(s, w, book))) continue;
      final name = '$bookmarkItem$pieceMark${w.uid}';
      final was =
          items[name] ??
          [for (final c in book.read.values) c.held.items[name]]
              .nonNulls
              .firstOrNull;
      if (was is! Map) continue;
      final range = (w.merged.items[rangeItem]! as Map)['pages'] as List;
      final now = {
        ...was.cast<String, Object?>(),
        'title': w.merged.items['${fieldItem}title'] ?? '',
        'ownItem': true,
        'pages': range,
        if (range.length > 1) 'range': true,
      };
      final fp = fingerprintOf(now);
      if (records[name]?.fp == fp) continue;
      items[name] = now;
      records[name] =
          records[name]?.replacedBy(fp, 0) ??
          ItemRecord(fp: fp, at: latestOf(w.merged.records));
    }
  }

  /// Whether [side] keeps its own pages of a book though the book gets
  /// others, and so everything that's on them: when it may not have those,
  /// or something on its own that this sync leaves alone would be lost.
  bool _keepsPages(SyncSide side, List<_Work> all) {
    final book = all.first;
    final own = book.read[side];
    if (own == null) return false;
    final merged = book.merged.items[docItem];
    if (merged == null) return true;
    if (own.held.records[docItem]!.fp == book.merged.records[docItem]!.fp) {
      return false;
    }
    if (!own.live) return _documentFrom(book) == null;
    if (!writable(side) ||
        _documentFrom(book) == null ||
        _left(side, Lane.details, book.uid)) {
      return true;
    }
    for (final w in all) {
      if (!w.live(side)) continue;
      // It would have to go.
      if (w.lost && !_mayTrash(side, w)) return true;
      if (options.annotations && !_left(side, Lane.annotations, w.uid)) {
        continue;
      }
      if (_stays(side, w, book) &&
          w.read[side]!.held.items.keys.any(
            (n) =>
                n.startsWith(inkItem) &&
                n != inkLayersItem &&
                !n.startsWith('${inkItem}x/') &&
                !w.pages.has(n.substring(inkItem.length)),
          )) {
        return true;
      }
    }
    return false;
  }
}
