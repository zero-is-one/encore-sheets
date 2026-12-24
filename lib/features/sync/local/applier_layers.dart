part of 'applier.dart';

/// Markings that come on a layer this device deleted.
extension on LocalApplier {
  /// [parts] with the markings new to [s] on shared layers deleted here on
  /// a layer of its own with that name, so they show. Those it has already
  /// stay on the layer they are on here: ink the user deleted with the
  /// layer stays unseen.
  Map<ScoreSection, SectionValue> _onOwnLayers(
    Score s,
    Map<ScoreSection, SectionValue> parts,
    SidePlan plan,
  ) {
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
    final here = inkPagesOf(mine).values.expand((l) => l).toList();
    final had = <String, Set<int>>{};
    for (final i in here) {
      (had[markOf(i)] ??= {}).add(layerOf(i));
    }
    final layers = inkLayersOf(v.data);
    final own = {for (final l in inkLayersOf(mine)) l['id']: l};
    final used = {
      ...here.map(layerOf),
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
    Object? put(Object? i) {
      final id = layerOf(i);
      if (i is! Map || !gone.contains(id)) return i;
      final on = had[markOf(i)];
      if (on != null && on.contains(id)) return i;
      final to = on?.first ?? (recovered[id] ??= fresh(id));
      if (own[to] case final l? when !layers.any((x) => x['id'] == to)) {
        layers.add(l);
      }
      return {...i, 'l': to};
    }

    final moved = {
      for (final e in pages.entries) e.key: [for (final i in e.value) put(i)],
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
}
