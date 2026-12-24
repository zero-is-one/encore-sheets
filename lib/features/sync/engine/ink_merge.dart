import '../../reader/annotation/layers/annotation_layer.dart';
import '../model/canonical.dart';
import '../model/ink_parts.dart';
import '../model/sync_plan.dart';

/// One side's annotations of a score: the marks on each page (by page id),
/// the score's own layers, what to call that side ("Anna's iPad"), and the
/// ids of the layers all its scores share.
class InkSide {
  InkSide({
    required this.pages,
    required this.layers,
    required this.name,
    required this.shared,
  });

  final Map<String, List<Object?>> pages;
  final List<Map<String, Object?>> layers;
  final String name;
  final Set<String> shared;
}

/// Whose version of a page (or of the layers: [inkLayersKey]) shows.
/// [clash]: the other side's was made without knowing it, so it's kept too.
typedef InkChoice = ({SyncSide from, bool clash});

/// Merges the annotations of one score that differ, so nothing either side
/// marked is lost: of a page both changed, the version chosen shows, and the
/// other goes on a hidden layer, named after its device, unless every mark
/// in it is in the one that shows anyway.
///
/// The result has the same content whichever side works it out, and merging
/// it again with either version adds nothing: a sync that was interrupted
/// and run again makes no second layer.
class InkMerge {
  InkMerge({
    required this.uid,
    required this.here,
    required this.there,
    required this.choose,
    required this.now,
    this.landsOn = _same,
  });

  final String uid;
  final InkSide here;
  final InkSide there;
  final InkChoice Function(String key) choose;
  final DateTime now;

  /// The page of the score as it will be that something on [page] of
  /// [side]'s goes on: another one when that page is gone.
  final String Function(SyncSide side, String page) landsOn;

  static String _same(SyncSide side, String page) => page;

  final Map<String, List<Object?>> _out = {};
  final Map<SyncSide, Map<String, List<Object?>>> _aside = {
    for (final s in SyncSide.values) s: {},
  };
  late final List<Map<String, Object?>> _layers;

  /// Whether a version went on a hidden layer.
  bool kept = false;

  InkSide _of(SyncSide s) => s == SyncSide.here ? here : there;

  ({Map<String, List<Object?>> pages, List<Map<String, Object?>> layers})
  run() {
    final chosen = choose(inkLayersKey);
    final other = chosen.from.other;
    final ids = {for (final l in _of(chosen.from).layers) l['id']};
    _layers = [
      ..._of(chosen.from).layers,
      if (chosen.clash)
        for (final l in _of(other).layers)
          if (!ids.contains(l['id'])) l,
    ];
    // In one order on both sides.
    for (final p in {
      ...here.pages.keys,
      ...there.pages.keys,
    }.toList()..sort()) {
      _page(p);
    }
    for (final side in SyncSide.values) {
      _addAside(side);
    }
    _out.removeWhere((_, items) => items.isEmpty);
    return (pages: _out, layers: _layers);
  }

  void _page(String p) {
    final (:from, :clash) = choose(p);
    List<Object?> on(SyncSide s) => _of(s).pages[p] ?? const [];
    // Gone from the score: only what somebody drew without knowing stays.
    final gone = SyncSide.values.any((s) => landsOn(s, p) != p);
    if (!gone) {
      (_out[p] ??= []).insertAll(0, on(from));
      _withLayersOf(from, on(from), on(from.other));
      if (clash) _takeOther(p, from.other, on(from.other), marksOf(on(from)));
      return;
    }
    for (final side in SyncSide.values) {
      if (side != from && !clash) continue;
      _takeOther(landsOn(side, p), side, on(side), const {});
    }
  }

  /// Sees that [items], taken from [side]'s page, are on a layer: one of
  /// that side's own that the other side deleted comes back if ink was put
  /// on it since ([before]: the other side's page).
  void _withLayersOf(SyncSide side, List<Object?> items, List<Object?> before) {
    final have = {for (final l in _layers) '${l['id']}'};
    final had = marksOf(before);
    for (final l in _of(side).layers) {
      final id = '${l['id']}';
      if (have.contains(id) || _of(side.other).shared.contains(id)) continue;
      if (items.any((i) => _layerOf(i) == id && !had.contains(markOf(i)))) {
        _layers.add(l);
      }
    }
  }

  /// Puts [side]'s version of a page ([items]) aside for the hidden layer
  /// of page [p], unless the page that shows [has] all of it. Marks that are
  /// on a hidden layer already, from an earlier sync, stay on that one.
  void _takeOther(
    String p,
    SyncSide side,
    List<Object?> items,
    Set<String> has,
  ) {
    final mine = <Object?>[];
    for (final i in items) {
      final id = int.tryParse(_layerOf(i)) ?? 0;
      if (!AnnotationLayer.isKept(id)) {
        mine.add(i);
        continue;
      }
      if (has.contains(markOf(i))) continue;
      (_out[p] ??= []).add(i);
      if (_layers.any((l) => l['id'] == id)) continue;
      _layers.addAll(_of(side).layers.where((l) => l['id'] == id));
    }
    if (mine.every((i) => has.contains(markOf(i)))) return;
    (_aside[side]![p] ??= []).addAll(mine);
  }

  /// Adds what was put aside of [side]'s on one layer of its own.
  void _addAside(SyncSide side) {
    final aside = _aside[side]!;
    if (aside.isEmpty) return;
    kept = true;
    final id = AnnotationLayer.keptId(
      contentKey({
        'score': uid,
        for (final e in aside.entries)
          e.key: [for (final i in e.value) markOf(i)],
      }),
    );
    for (final MapEntry(key: p, value: items) in aside.entries) {
      (_out[p] ??= []).addAll([
        for (final i in items)
          if (i is Map) {...i.cast<String, Object?>(), 'l': id} else i,
      ]);
    }
    if (!_layers.any((l) => l['id'] == id)) {
      _layers.add({'id': id, 'name': keptLayerName(_of(side).name, now)});
    }
  }

  static String _layerOf(Object? item) =>
      item is Map ? '${item['l'] ?? 0}' : '0';
}

/// "From Anna's iPad, Dec 16": the layer with another device's version. A
/// saved, user-renamable name: kept in English, like the other layers'.
String keptLayerName(String device, DateTime at) {
  const months = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', //
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
  ];
  final day = at.toLocal();
  final name = device.trim().isEmpty ? 'another device' : device.trim();
  return 'From $name, ${months[day.month - 1]} ${day.day}';
}

/// Whether the page [had] has a mark [now] lacks.
bool losesMarks(List<Object?> had, List<Object?> now) {
  final has = marksOf(now);
  return had.any((i) => !has.contains(markOf(i)));
}
