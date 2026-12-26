part of 'planner.dart';

/// Settling what's in a score.
extension on Planner {
  /// Works out what [w] is now ([_Work.merged]) and on which pages.
  void _mergeScore(_Work w, _Work book) {
    final (a, b) = (w.read[SyncSide.here], w.read[SyncSide.there]);
    if (a == null || b == null) {
      final one = (a ?? b)!;
      w.merged = (items: {...one.held.items}, records: {...one.held.records});
      if (w.trashed case (:final side, :final held)) {
        // Changed before it went with its pages.
        final (x, y) = side == SyncSide.here
            ? _sameRecording(held, _plain(one.held))
            : _sameRecording(_plain(one.held), held);
        w.merged = _merge(
          x,
          y,
          uid: w.uid,
          lane: (name) => laneOf(sectionOf(name)),
        );
        if (one.held.records[existsItem] case final there?) {
          w.merged.records[existsItem] = there;
        }
        _track(w.merged, x, y, coming: _coming(w.uid, ScoreSection.audio));
      }
    } else {
      final (x, y) = _sameRecording(_plain(a.held), _plain(b.held));
      w.merged = _merge(
        x,
        y,
        uid: w.uid,
        lane: (name) => laneOf(sectionOf(name)),
        paired: _paired.contains(w.uid),
      );
      for (final MapEntry(key: name, value: pages) in w.regained.entries) {
        final merged = w.merged.items[name];
        if (merged is! Map) continue;
        final value = {
          ...merged,
          'pages': pages,
          if (name != rangeItem && pages.length > 1) 'range': true,
        };
        final fp = fingerprintOf(value);
        final was = w.merged.records[name]!;
        if (was.fp == fp) continue;
        w.merged.items[name] = value;
        w.merged.records[name] = was.replacedBy(fp, 0);
      }
      w.merged.records.remove(existsItem);
      final back = [
        for (final c in [a, b]) c.held.records[existsItem],
      ].nonNulls.where((r) => !r.gone);
      if (back.isNotEmpty) {
        w.merged.records[existsItem] = back.reduce(
          (p, q) => p.at >= q.at ? p : q,
        );
      }
      _track(w.merged, x, y, coming: _coming(w.uid, ScoreSection.audio));
    }
    final (:items, :records) = w.merged;
    if (!w.isPiece) {
      _document(w);
      w.pages = PageLayout(
        (items[docItem] as Map?)?['pages'] is List
            ? ((items[docItem]! as Map)['pages'] as List).cast()
            : (a ?? b)!.pages.ids,
      );
    } else {
      final ids = book.own.isEmpty ? (a ?? b)!.pages.ids : book.pages.ids;
      final all = PageLayout(ids);
      final range = items[rangeItem] as Map?;
      final of = ((range?['pages'] as List?) ?? const []).cast<String>();
      final at = all.find(of);
      w.lost = at == null;
      w.pages = all.startingAt(at?.start ?? (a ?? b)!.pages.from);
      if (at != null) {
        final now = {...range!, 'pages': all.range(at.start, at.end)};
        final fp = fingerprintOf(now);
        if (records[rangeItem]!.fp != fp) {
          items[rangeItem] = now;
          records[rangeItem] = records[rangeItem]!.replacedBy(fp, 0);
        }
      }
    }
    if (a != null && b != null) _ink(w, a, b);
  }

  bool _coming(String uid, ScoreSection section) =>
      SyncSide.values.any((s) => _snap(s).isComing(uid, section));

  /// [held] without its record of being there: that's no part of the score.
  static Held _plain(Held held) =>
      (items: held.items, records: {...held.records}..remove(existsItem));

  /// The PDF both get, by who has the file.
  void _document(_Work w) {
    final from = _documentFrom(w);
    if (from == null || w.read.length < 2) return;
    final won = w.read[from]!.held;
    final lost = w.read[from.other]!.held;
    final (:items, :records) = w.merged;
    items[docItem] =
        lacksFile(won.items[docItem]) &&
            won.records[docItem]!.fp == lost.records[docItem]!.fp
        ? lost.items[docItem]
        : won.items[docItem];
    if (records[docItem]!.fp != won.records[docItem]!.fp) {
      records[docItem] = records[docItem]!.replacedBy(
        won.records[docItem]!.fp,
        won.records[docItem]!.at,
      );
    }
  }

  /// [a] and [b] with one name for a recording they both have, when a side
  /// that's missing the file can't tell which it was: by its name and
  /// length.
  static (Held, Held) _sameRecording(Held a, Held b) {
    final (x, y) = (a.items[trackItem], b.items[trackItem]);
    if (x is! Map || y is! Map || lacksFile(x) == lacksFile(y)) return (a, b);
    if (x['name'] != y['name'] || x['ms'] != y['ms']) return (a, b);
    final (whole, lacks) = lacksFile(x) ? (y, a) : (x, b);
    final h = whole['h'];
    final known = (lacks.items[trackItem]! as Map)['h'] as String? ?? '';
    if (known.isNotEmpty && known != h) return (a, b);
    Map<String, Object?> told(Object? v, String key) => {
      ...(v! as Map).cast<String, Object?>(),
      key: h,
    };
    final now = {
      ...lacks.items,
      trackItem: told(lacks.items[trackItem], 'h')
        ..remove(isMissing)
        ..[fileOf] = whole[fileOf],
      if (lacks.items[cuesItem] case final cues?) cuesItem: told(cues, 'of'),
    };
    final held = (
      items: now,
      records: renamed(lacks.items, now, lacks.records, (n) => n),
    );
    return identical(lacks, a) ? (held, b) : (a, held);
  }

  /// Which recording [merged], of [a] and [b], has: one there's a file of;
  /// and the page turns learned with that one, not those of another.
  void _track(Held merged, Held a, Held b, {required bool coming}) {
    final (:items, :records) = merged;
    void take(Held from, String name) {
      final r = from.records[name];
      if (r == null || r.gone || records[name]?.fp == r.fp) return;
      items[name] = from.items[name];
      records[name] = records[name]?.replacedBy(r.fp, r.at) ?? r;
    }

    final (x, y) = (a.items[trackItem], b.items[trackItem]);
    if (!coming && x != null && y != null && lacksFile(x) != lacksFile(y)) {
      final from = lacksFile(x) ? SyncSide.there : SyncSide.here;
      final whole = from == SyncSide.here ? a : b;
      if (_source != from.other) {
        take(whole, trackItem);
      } else if ((x as Map)['h'] != (y as Map)['h']) {
        // Another recording than the source is missing: it stays, with its
        // own page turns.
        for (final name in const [trackItem, cuesItem]) {
          items.remove(name);
          records.remove(name);
          if (whole.items[name] case final own?) items[name] = own;
          if (whole.records[name] case final own?) records[name] = own;
        }
        return;
      }
    }
    final h = (items[trackItem] as Map?)?['h'];
    bool fits(Held of) => (of.items[cuesItem] as Map?)?['of'] == h;
    if (h != null && items[cuesItem] != null && !fits(merged)) {
      for (final of in [a, b]) {
        if (_source == null && fits(of)) take(of, cuesItem);
      }
    }
    if (items[cuesItem] != null && (h == null || !fits(merged))) {
      items.remove(cuesItem);
      records.remove(cuesItem);
    }
  }

  /// The annotations of [w], [a] here and [b] there: page by page, a version
  /// that would be lost on a hidden layer.
  void _ink(_Work w, _Copy a, _Copy b) {
    if (!options.annotations) return;
    final (:items, :records) = w.merged;
    if (_source != null || options.merges) {
      _saysReplaced(w);
      return;
    }
    final picks = <String, InkChoice>{};
    InkChoice choose(String key) => picks.putIfAbsent(key, () {
      final name = '$inkItem$key';
      final (ra, rb) = (a.held.records[name], b.held.records[name]);
      if (ra == null && rb == null) return (from: SyncSide.here, clash: false);
      final p = _choose(ra, rb);
      return (from: p.first ? SyncSide.here : SyncSide.there, clash: p.clash);
    });
    InkSide side(SyncSide s, _Copy c) => InkSide(
      pages: {
        for (final MapEntry(:key, :value) in c.held.items.entries)
          if (_isInkPage(key))
            key.substring(inkItem.length): (value! as List).cast(),
      },
      layers: [
        for (final l in (c.held.items[inkLayersItem] as List?) ?? const [])
          (l as Map).cast(),
      ],
      name:
          c.score.sections[ScoreSection.annotations]?.by ??
          (s == SyncSide.here ? hereName : thereName),
      shared: {..._snap(s).layers.keys},
    );
    final merge = InkMerge(
      uid: w.uid,
      here: side(SyncSide.here, a),
      there: side(SyncSide.there, b),
      choose: choose,
      now: now,
      landsOn: (s, page) {
        if (w.pages.has(page)) return page;
        final at = w.read[s]!.pages.indexOf(page);
        return at == null || w.pages.length == 0
            ? page
            : w.pages.idAt(min(at, w.pages.length - 1));
      },
    );
    final (:pages, :layers) = merge.run();
    if (merge.kept) plan.keptInk.add(w.uid);
    final now_ = <String, Object?>{
      for (final e in pages.entries) '$inkItem${e.key}': e.value,
      if (layers.isNotEmpty) inkLayersItem: layers,
    };
    for (final name in {
      ...items.keys.where((n) => _isInkPage(n) || n == inkLayersItem),
      ...now_.keys,
    }.toList()) {
      final value = now_[name];
      final fp = value == null ? '' : fingerprintOf(value);
      if (value == null) {
        items.remove(name);
      } else {
        items[name] = value;
      }
      final was = records[name];
      if (was?.fp == fp) continue;
      records[name] =
          was?.replacedBy(fp, 0) ??
          ItemRecord(
            fp: fp,
            at:
                latestOf({
                  for (final c in [a, b])
                    for (final e in c.held.records.entries)
                      if (_isInkPage(e.key)) '${c.live}/${e.key}': e.value,
                }) +
                1,
          );
    }
  }

  static bool _isInkPage(String name) =>
      name.startsWith(inkItem) &&
      name != inkLayersItem &&
      !name.startsWith('${inkItem}x/');

  /// Notes the sides whose marks, newer than what they get, are replaced.
  void _saysReplaced(_Work w) {
    for (final side in SyncSide.values) {
      final own = w.read[side];
      if (own == null ||
          !own.live ||
          !writable(side) ||
          _left(side, Lane.annotations, w.uid)) {
        continue;
      }
      final from = w.read[side.other]!.held;
      final since =
          switch (w.own[side.other]!.score.sections[ScoreSection.annotations]) {
            final v? => millisOf(v.at),
            _ => 0,
          };
      for (final MapEntry(key: name, :value) in own.held.items.entries) {
        if (!_isInkPage(name)) continue;
        final (mine, theirs) = (own.held.records[name]!, from.records[name]);
        if (theirs != null && theirs.knows(mine)) continue;
        if (mine.at <= (theirs?.at ?? since)) continue;
        if (losesMarks(
          (value! as List).cast(),
          ((w.merged.items[name] as List?) ?? const []).cast(),
        )) {
          plan.replacedInk[side]!.add(w.uid);
        }
      }
    }
  }
}
