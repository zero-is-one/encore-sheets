part of 'applier.dart';

/// Markings that come on a layer this device deleted.
extension on LocalApplier {
  /// [parts] with the markings new to [s] on shared layers deleted here on
  /// a layer of its own with that name, so they show. Those it has already
  /// stay on the layer they are on here: ink the user deleted with the
  /// layer stays unseen. [was]: the score before this.
  Map<ScoreSection, SectionValue> _onOwnLayers(
    Score s,
    Map<ScoreSection, SectionValue> parts,
    SidePlan plan, {
    Score? was,
  }) {
    const section = ScoreSection.annotations;
    final v = parts[section];
    final gone = {
      for (final id in SharedLayers.deleted)
        if (SharedLayers.byId(id) == null && plan.layers.containsKey('$id')) id,
    };
    if (v == null || gone.isEmpty) return parts;
    final pages = inkPagesOf(v.data);
    int layerOf(Object? i) => i is Map ? i['l'] as int? ?? 0 : 0;
    if (!pages.values.any((l) => l.any((i) => gone.contains(layerOf(i))))) {
      return parts;
    }
    final mine = _stamps.toSync(AppStorage.read('ink/${s.id}'));
    final here = inkPagesOf(mine);
    final on = _layersHere(s, was, here, pages, gone, layerOf);
    final layers = inkLayersOf(v.data);
    final own = {for (final l in inkLayersOf(mine)) l['id']: l};
    final used = {
      for (final l in here.values) ...l.map(layerOf),
      for (final l in pages.values) ...l.map(layerOf),
    };

    /// The layer for new ink on deleted layer [id]: every device makes the
    /// same one, unless that was deleted here too.
    int fresh(int id) {
      for (var n = 0; ; n++) {
        final to = AnnotationLayer.recoveredId(
          contentKey({'score': s.uid, 'layer': id, 'n': n}),
        );
        if (own.containsKey(to) || layers.any((l) => l['id'] == to)) return to;
        if (used.contains(to)) continue;
        layers.add({'id': to, 'name': plan.layers['$id']});
        return to;
      }
    }

    final recovered = <int, int>{};
    Object? put(Object? i, int? had) {
      final id = layerOf(i);
      if (i is! Map || !gone.contains(id) || had == id) return i;
      final to = had ?? (recovered[id] ??= fresh(id));
      if (own[to] case final l? when !layers.any((x) => x['id'] == to)) {
        layers.add(l);
      }
      return {...i, 'l': to};
    }

    final moved = {
      for (final e in pages.entries)
        e.key: [for (final (n, i) in e.value.indexed) put(i, on[(e.key, n)])],
    };
    final data = {
      ...(v.data! as Map).cast<String, Object?>(),
      ...moved,
      if (layers.isNotEmpty) inkLayersKey: layers,
    };
    if (contentKey(data) == v.key) return parts;
    return {
      ...parts,
      // Later than what was sent, so the next sync takes it from here.
      section: SectionValue(
        at: v.at.add(const Duration(milliseconds: 1)),
        data: data,
        by: v.by,
      ),
    };
  }

  /// The layer each mark that comes for [s] on a layer in [gone] is on here
  /// already, by its page and place in [pages]; none for a new one. [here]
  /// is what's on the pages [was] showed. Each mark here stands for one that
  /// comes: on the same page if it can, else on the one it was moved to.
  Map<(String, int), int> _layersHere(
    Score s,
    Score? was,
    Map<String, List<Object?>> here,
    Map<String, List<Object?>> pages,
    Set<int> gone,
    int Function(Object? mark) layerOf,
  ) {
    final left = <String, List<({String page, int layer})>>{};
    for (final MapEntry(key: page, value: items) in here.entries) {
      for (final i in items) {
        (left[markOf(i)] ??= []).add((page: page, layer: layerOf(i)));
      }
    }
    // The page a piece that starts elsewhere now had it on ([_restarted]).
    final by = was == null ? 0 : s.from - was.from;
    final count = math.max(
      Library.shared.scoreByUid(s.parent)?.pages ?? 0,
      math.max(s.to, was?.from ?? 0) + 1,
    );
    String before(String page) =>
        by == 0 ? page : '${(int.parse(page) + by) % count}';
    // Where the pages of another PDF, or book, were isn't known: a mark like
    // one here is taken for that one, so none that was deleted shows.
    final known = !_repaged.contains(s.id) && s.parent == (was ?? s).parent;

    final marks = {
      for (final e in pages.entries) e.key: [...e.value.map(markOf)],
    };
    final on = <(String, int), int>{};
    void match({bool page = false, bool layer = false}) {
      for (final MapEntry(:key, :value) in pages.entries) {
        for (final (n, i) in value.indexed) {
          final id = layerOf(i);
          // One on a layer that's still here only takes its own.
          if (on.containsKey((key, n)) ||
              !gone.contains(id) && !(page && layer)) {
            continue;
          }
          final like = left[marks[key]![n]];
          final at = like?.indexWhere(
            (x) =>
                (!page || x.page == before(key)) && (!layer || x.layer == id),
          );
          if (like == null || at == null || at < 0) continue;
          on[(key, n)] = like[at].layer;
          if (known) like.removeAt(at);
        }
      }
    }

    if (known) {
      match(page: true, layer: true);
      match(page: true);
    }
    match(layer: true);
    match();
    return on;
  }
}
