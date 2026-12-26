part of 'planner.dart';

/// Fitting a settled score to a side, and saying what changes there.
extension on Planner {
  /// Makes [w] on [side] what it is now, or deletes it there. [held]: that
  /// side keeps the pages it has, and what's on them.
  void _scoreOn(SyncSide side, _Work w, _Work book, {required bool held}) {
    if (w.own.isEmpty) return;
    if (!_stays(side, w, book, held: held)) {
      if (w.live(side)) {
        _trash(side, w, book);
      } else if (_given(side, w) && _noFile(side, w)) {
        _log(SyncEventKind.noPdf, name: w.title, uid: w.uid, side: side);
      }
      return;
    }
    if (!writable(side)) return;
    _live[side]!.add(w.uid);
    final own = w.own[side];
    final live = w.live(side);
    final fit = _Fit(this, side, w, book, holds: held);
    final (:items, :records) = fit.held;
    final key = scoreKey(w.uid);
    if (!live ||
        !sameRecords(own!.score.records!, records) ||
        _rerecorded[side]!.contains(key)) {
      plan.of(side).records[key] = records;
    }

    final now = ScoreComposer(items, fit.pages);
    final parts = <ScoreSection, SectionValue>{};
    final relaid = <ScoreSection>{};
    for (final section in ScoreSection.values) {
      if (section == ScoreSection.display) continue;
      if (own == null && fit.keeps(section)) continue;
      bool of(String name) => sectionOf(name) == section;
      final was = own?.score.sections[section];
      if (live &&
          !(section == ScoreSection.details &&
              _rewritten[side]!.contains(key))) {
        final same = _sameItems(own!.held, fit.held, of);
        if (same && fit.pages.sameAs(own.pages)) continue;
        final before = ScoreComposer(own.held.items, own.pages);
        if (contentKey(before.section(section, own: was)) ==
            contentKey(now.section(section, own: was))) {
          continue;
        }
        if (_sameItems(w.read[side]!.held, fit.held, of)) {
          relaid.add(section);
        }
      }
      final at = latestOf({
        for (final e in records.entries)
          if (of(e.key)) e.key: e.value,
      });
      parts[section] = SectionValue(
        at: at == 0 ? was?.at ?? dateOf(0) : dateOf(at),
        data: now.section(section, own: was),
        by: section != ScoreSection.annotations
            ? null
            : side == SyncSide.there && thereIsFolder
            ? hereName
            : w.own[side.other]?.score.sections[section]?.by,
      );
    }
    final back = records[existsItem];
    if (parts.isEmpty &&
        live &&
        w.only == null &&
        _hearsBack(own!.score.records!, records)) {
      parts[ScoreSection.display] = SectionValue(
        at: dateOf(back!.at),
        data: null,
      );
    }
    if (parts.isEmpty) {
      // What only that side has of it (the page turns of its takes) goes
      // along with its pages.
      final doc = own?.score.sections[ScoreSection.document];
      if (!live || doc == null || fit.order == null) return;
      parts[ScoreSection.document] = doc;
      relaid.add(ScoreSection.document);
    }
    if (!live &&
        back != null &&
        parts.values.every((v) => millisOf(v.at) < back.at)) {
      parts[ScoreSection.display] = SectionValue(
        at: dateOf(back.at),
        data: null,
      );
    }
    final title = '${items['${fieldItem}title'] ?? w.title}';
    plan
        .of(side)
        .ops
        .add(
          PutScore(
            SideScore(
              uid: w.uid,
              title: title,
              parent: w.any.parent,
              sections: parts,
            ),
            isNew: !live,
            relaid: relaid,
            order: fit.order,
            keepsTrack:
                live &&
                parts.containsKey(ScoreSection.audio) &&
                _addedToo(side, w, items[trackItem]),
          ),
        );
    if (!live) {
      _log(SyncEventKind.adding, name: title, uid: w.uid, side: side);
      return;
    }
    for (final lane in {
      for (final s in parts.keys)
        if (!relaid.contains(s)) laneOf(s),
    }) {
      _log(
        SyncEventKind.updating,
        name: title,
        uid: w.uid,
        side: side,
        lane: lane,
      );
    }
  }

  /// Whether [side] has a recording of its own on [w], other than [gets],
  /// which was put on without knowing of it.
  bool _addedToo(SyncSide side, _Work w, Object? gets) {
    final (own, from) = (w.read[side]?.held, w.read[side.other]?.held);
    final (mine, theirs) = (own?.records[trackItem], from?.records[trackItem]);
    if (_source != null || mine == null || theirs == null) return false;
    final has = own!.items[trackItem];
    return has is Map &&
        gets is Map &&
        has['h'] != gets['h'] &&
        !theirs.gone &&
        !theirs.knows(mine) &&
        !mine.knows(theirs);
  }

  void _trash(SyncSide side, _Work w, _Work book) {
    final s = w.own[side]!.score;
    final after = dateOf(w.aliveAt(side) + 1);
    var at = w.only == side ? w.fate.delete ?? after : after;
    // A piece deleted by itself doesn't go with its book, whenever that was.
    if (w.only == side && w.fate.delete != null) {
      final itself = w.goneItself[side.other];
      if (itself != null &&
          itself != book.goneItself[side.other] &&
          !itself.isBefore(after)) {
        at = itself;
      }
    }
    _live[side]!.remove(w.uid);
    plan
        .of(side)
        .ops
        .add(TrashScore(uid: w.uid, title: s.title, at: at, parent: s.parent));
    _log(SyncEventKind.trashing, name: s.title, uid: w.uid, side: side);
  }

  /// What each category lists on [side], and which take one value only.
  ({Map<String, Set<String>> values, Set<String> single}) _categoriesOn(
    SyncSide side,
  ) => _categories.putIfAbsent(side, () {
    final values = <String, Set<String>>{};
    final single = <String>{};
    for (final l in _libraries[side]!.values) {
      for (final MapEntry(key: name, :value) in l.items.entries) {
        if (name.startsWith(categoryItem)) {
          final uid = name.substring(categoryItem.length);
          values[uid] ??= {};
          if ((value! as Map)['single'] == true) single.add(uid);
        } else if (name.startsWith(listedItem)) {
          final rest = name.substring(listedItem.length);
          final cut = rest.indexOf('/');
          (values[rest.substring(0, cut)] ??= {}).add(rest.substring(cut + 1));
        }
      }
    }
    return (values: values, single: single);
  });
}

/// Whether a side with records [own], about to get [now], hears that the
/// thing came back after it was deleted elsewhere. That's a change like
/// any other: who still has the deletion must hear of it from there too.
bool _hearsBack(Records own, Records now) {
  final (was, back) = (own[existsItem], now[existsItem]);
  return back != null &&
      !back.gone &&
      (was == null || was.gone || was.at < back.at);
}

/// What a score comes to on one side: what both sides came to, with what
/// that side keeps of its own, on the pages it has there, and nothing its
/// libraries and categories don't know.
class _Fit {
  _Fit(this.planner, this.side, this.w, _Work book, {required bool holds})
    : keepsPages = holds && w.own[side] != null {
    _pages(book, held: holds);
    _take();
    _libraries();
    _recording();
    final own = _own?.held.items ?? const <String, Object?>{};
    final now = onPages(_items, pages);
    _records.removeWhere(
      (name, r) => _items.containsKey(name) && !now.containsKey(name),
    );
    for (final e in now.entries) {
      // A bookmark some of whose pages are gone.
      final r = _records[e.key]!;
      if (!isOrder(e.key) && !identical(e.value, _items[e.key])) {
        _records[e.key] = r.replacedBy(fingerprintOf(e.value), 0);
      }
    }
    // Of the links that are left.
    if (now.containsKey(linksOrder)) {
      final order = arranged(
        (now[linksOrder]! as List).cast(),
        const [],
        arrangedBy(linksOrder, now),
      );
      if (order.isEmpty) {
        now.remove(linksOrder);
        _records.remove(linksOrder);
      } else {
        now[linksOrder] = order;
        _records[linksOrder] = _records[linksOrder]!.copyWith(order: order);
      }
    }
    held = (
      items: {
        // As it has them, and then what's new.
        for (final name in own.keys)
          if (now.containsKey(name)) name: now[name],
        ...now,
      },
      records: _came(),
    );
  }

  final Planner planner;
  final SyncSide side;
  final _Work w;

  /// That side keeps its pages, and those it has of [w].
  final bool keepsPages;

  final Items _items = {};
  final Records _records = {};
  late final Held held;
  late final PageLayout pages;

  bool get _live => w.live(side);

  /// As that side has it, naming pages as [pages] does.
  _Copy? get _own => keepsPages ? w.own[side] : w.read[side];

  /// Whether that side keeps its own of part [section].
  bool keeps(ScoreSection section) {
    final left = _live && planner._left(side, laneOf(section), w.uid);
    return left ||
        switch (section) {
          ScoreSection.annotations => !planner.options.annotations,
          ScoreSection.audio =>
            !planner.options.audio ||
                _live && planner._coming(w.uid, ScoreSection.audio),
          ScoreSection.document =>
            _live && planner._coming(w.uid, ScoreSection.document),
          _ => false,
        };
  }

  /// Whether item [name] is about pages.
  static bool _onPages(String name) => switch (sectionOf(name)) {
    ScoreSection.document || ScoreSection.annotations => true,
    ScoreSection.details =>
      name == linksOrder || name.startsWith('m/') && !name.startsWith('m/x/'),
    _ => name == cuesItem,
  };

  void _pages(_Work book, {required bool held}) {
    if (keepsPages) {
      pages = w.own[side]!.pages;
      return;
    }
    if (held && w.isPiece) {
      pages = book.own[side]!.pages.startingAt(planner._on(side, w, book)!);
      return;
    }
    if (w.isPiece && keeps(ScoreSection.document) && _own != null) {
      // Its own pages, wherever they are in the book now.
      final of = (_own!.held.items[rangeItem] as Map?)?['pages'] as List?;
      final all = w.pages.startingAt(0);
      if (all.find([...?of?.cast<String>()]) case final at?) {
        pages = all.startingAt(at.start);
        return;
      }
    }
    pages = w.pages;
  }

  void _take() {
    bool own(String name) =>
        keeps(sectionOf(name)) || keepsPages && _onPages(name);
    for (final (from, mine) in [
      (w.merged, false),
      if (_own case final o?) (o.held, true),
    ]) {
      for (final e in from.records.entries) {
        if (e.key == existsItem || own(e.key) != mine) continue;
        _records[e.key] = e.value;
        if (from.items.containsKey(e.key)) _items[e.key] = from.items[e.key];
      }
    }
  }

  void _drop(String name) {
    _items.remove(name);
    _records.remove(name);
  }

  void _libraries() {
    final (:values, :single) = planner._categoriesOn(side);
    final only = <String, String>{};
    for (final name in _items.keys.toList()) {
      if (name.startsWith(libraryItem)) {
        final uid = name.substring(libraryItem.length);
        if (planner._libraryGone(side, uid)) _drop(name);
      }
      if (!name.startsWith(valueItem)) continue;
      final rest = name.substring(valueItem.length);
      final cut = rest.indexOf('/');
      final category = rest.substring(0, cut);
      if (!(values[category]?.contains(rest.substring(cut + 1)) ?? false)) {
        _drop(name);
        continue;
      }
      if (!single.contains(category)) continue;
      final other = only[category];
      if (other == null) {
        only[category] = name;
        continue;
      }
      // Two devices each gave it one: the later stays.
      final later = pick(_records[name]!, _records[other]!).first;
      final out = later ? other : name;
      if (later) only[category] = name;
      _items.remove(out);
      _records[out] = _records[out]!.replacedBy('', 0);
    }
  }

  /// Page turns go with the recording they were learned with, and a
  /// recording nobody has the file of only where it's kept for others.
  void _recording() {
    final track = _items[trackItem];
    if (track != null &&
        lacksFile(track) &&
        _own?.held.items[trackItem] == null &&
        !(side == SyncSide.there && planner.thereIsFolder)) {
      _drop(trackItem);
    }
    final of = (_items[trackItem] as Map?)?['h'];
    final cues = _items[cuesItem];
    if (cues is Map && (of == null || cues['of'] != of)) _drop(cuesItem);
  }

  /// The records, with whether it came back from being deleted.
  Records _came() {
    final was = w.merged.records[existsItem];
    final all = {..._records, if (was != null && !was.gone) existsItem: was};
    final goneAt = w.only == null ? null : w.goneAt[w.only!.other];
    final given = !_live || w.only == side && w.fate.give && _givenOut;
    return goneAt == null || !given ? all : planner._cameBack(all, goneAt);
  }

  /// Whether the side that deleted it gets it back.
  bool get _givenOut =>
      planner.writable(side.other) &&
      !planner._left(side.other, Lane.newScores, w.uid);

  /// For each page it shows now, the one it was there; null when it's all as
  /// it was, or new there.
  List<int?>? get order {
    final own = _own;
    if (own == null || pages.sameAs(w.own[side]!.pages)) return null;
    final out = [
      for (var i = 0; i < pages.length; i++) own.pages.indexOf(pages.idAt(i)),
    ];
    return out.length == own.pages.length &&
            out.indexed.every((e) => e.$1 == e.$2)
        ? null
        : out;
  }
}
