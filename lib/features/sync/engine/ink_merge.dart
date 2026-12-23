import 'dart:math';

import 'package:flutter/foundation.dart' show mapEquals;

import '../../reader/annotation/layers/annotation_layer.dart';
import '../model/canonical.dart';
import '../model/ink_parts.dart';
import '../model/snapshot.dart';
import '../model/sync_plan.dart';

/// One side's annotations of a score: their content, what to call that side
/// ("Anna's iPad"), and the ids of the layers all its scores share.
typedef InkSide = ({SectionValue? value, String name, Set<String> shared});

/// The annotations both sides get. [kept]: one side's version of some pages
/// went on a hidden layer. [byClock]: the dates decided what shows.
typedef MergedInk = ({Object? data, bool kept, bool byClock});

/// Merges the annotations of one score that differ, so nothing either side
/// marked is lost:
///
/// - a page only one side changed since the last sync is taken from it;
/// - of a page both changed, the newer version shows, and the other goes on
///   one hidden layer, named after its device, unless every mark in it is in
///   the newer version anyway.
///
/// With [shown] the two sides' pages don't line up (the PDF changed): that
/// side's annotations show as they are, and the pages the other side changed
/// go on the hidden layer, at the same page numbers (the last page, for
/// those past the end).
///
/// The result has the same content whichever side works it out, and merging
/// it again with either version adds nothing: a sync that was interrupted
/// and run again makes no second layer.
class InkMerge {
  InkMerge({
    required this.uid,
    required this.here,
    required this.there,
    required this.was,
    required this.now,
    this.edited,
    this.shown,
    this.pages = 0,
  });

  final String uid;
  final InkSide here;
  final InkSide there;

  /// The fingerprint a page (or the layers) had after the last sync, null
  /// when it isn't known (then both sides count as having changed it).
  final String? Function(String key) was;

  final DateTime now;

  /// The only side that was marked at all, where the dates don't say so.
  final SyncSide? edited;
  final SyncSide? shown;

  /// How many pages the score has ([shown]; 0: not known).
  final int pages;

  final Map<String, List<Object?>> _out = {};
  final Map<String, List<Object?>> _other = {};
  bool _byClock = false;

  InkSide _of(SyncSide s) => s == SyncSide.here ? here : there;

  Map<String, String> _keys(SyncSide s) => _of(s).value?.inkKeys ?? const {};

  late final _pages = {
    for (final s in SyncSide.values) s: inkPagesOf(_of(s).value?.data),
  };
  late final _layers = {
    for (final s in SyncSide.values) s: inkLayersOf(_of(s).value?.data),
  };

  /// The side whose annotations changed last; alike, the larger content, so
  /// both sides pick the same.
  late final SyncSide newer = () {
    if (edited case final side?) return side;
    final a = here.value?.at ?? DateTime.utc(1970);
    final b = there.value?.at ?? DateTime.utc(1970);
    if (a != b) return a.isAfter(b) ? SyncSide.here : SyncSide.there;
    return (here.value?.key ?? '').compareTo(there.value?.key ?? '') >= 0
        ? SyncSide.here
        : SyncSide.there;
  }();

  bool _changed(SyncSide s, String key) {
    final old = was(key);
    return old == null || (_keys(s)[key] ?? '') != old;
  }

  /// The one side that changed [key]; null when both did.
  SyncSide? _only(String key) {
    final a = _changed(SyncSide.here, key);
    final b = _changed(SyncSide.there, key);
    return a == b ? null : (a ? SyncSide.here : SyncSide.there);
  }

  MergedInk run() {
    final top = shown ?? newer;
    final layers = shown == null ? _mergedLayers() : [..._layers[top]!];
    if (shown == null) {
      _mergePages(layers);
    } else {
      _keepApart(layers);
    }
    final kept = _addOther(top, layers);
    final data = <String, Object?>{
      // Whatever else a later version keeps with the ink.
      for (final s in [top.other, top])
        if (_of(s).value?.data case final Map<Object?, Object?> m)
          for (final e in m.entries)
            if ('${e.key}' != inkLayersKey && int.tryParse('${e.key}') == null)
              '${e.key}': e.value,
      for (final e in _out.entries)
        if (e.value.isNotEmpty) e.key: e.value,
      if (layers.isNotEmpty) inkLayersKey: layers,
    };
    return (data: data.isEmpty ? null : data, kept: kept, byClock: _byClock);
  }

  /// The score's own layers: the list of the side that changed it; if both
  /// did, the newer one's, then those only the other has.
  List<Map<String, Object?>> _mergedLayers() {
    if (_keys(SyncSide.here)[inkLayersKey] ==
        _keys(SyncSide.there)[inkLayersKey]) {
      return [..._layers[SyncSide.here]!];
    }
    if (_only(inkLayersKey) case final side?) return [..._layers[side]!];
    _byClock = true;
    final first = _layers[newer]!;
    final ids = {for (final l in first) l['id']};
    return [
      ...first,
      for (final l in _layers[newer.other]!)
        if (!ids.contains(l['id'])) l,
    ];
  }

  void _mergePages(List<Map<String, Object?>> layers) {
    final all = {
      ..._pages[SyncSide.here]!.keys,
      ..._pages[SyncSide.there]!.keys,
    };
    for (final p in all) {
      List<Object?> on(SyncSide s) => _pages[s]![p] ?? const [];
      if (_keys(SyncSide.here)[p] == _keys(SyncSide.there)[p]) {
        _out[p] = [...on(SyncSide.here)];
        continue;
      }
      final only = _only(p);
      final from = only ?? newer;
      _out[p] = [...on(from)];
      _withLayersOf(from, on(from), on(from.other), layers);
      if (only != null) continue;
      _byClock = true;
      _takeOther(p, from.other, on(from.other), marksOf(on(from)), layers);
    }
  }

  /// [shown]'s pages as they are; the other side's changed ones to the
  /// hidden layer. A mark [shown] has on any page counts as there: page
  /// edits move marks along with their pages.
  void _keepApart(List<Map<String, Object?>> layers) {
    final side = shown!;
    _out.addAll({
      for (final e in _pages[side]!.entries) e.key: [...e.value],
    });
    final has = marksOf(_pages[side]!.values.expand((items) => items));
    for (final MapEntry(key: p, value: items) in _pages[side.other]!.entries) {
      if (!_changed(side.other, p)) continue;
      final at = pages > 0 ? min(int.parse(p), pages - 1) : int.parse(p);
      _takeOther('$at', side.other, items, has, layers);
    }
  }

  /// Sees that [items], taken from [side]'s page, are on a layer: one of
  /// that side's own that the other side deleted comes back if ink was put
  /// on it since ([before]: the other side's page).
  void _withLayersOf(
    SyncSide side,
    List<Object?> items,
    List<Object?> before,
    List<Map<String, Object?>> layers,
  ) {
    final have = {for (final l in layers) '${l['id']}'};
    final had = marksOf(before);
    for (final l in _layers[side]!) {
      final id = '${l['id']}';
      if (have.contains(id) || _of(side.other).shared.contains(id)) continue;
      if (items.any((i) => _layerOf(i) == id && !had.contains(markOf(i)))) {
        layers.add(l);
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
    List<Map<String, Object?>> layers,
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
      if (layers.any((l) => l['id'] == id)) continue;
      layers.addAll(_layers[side]!.where((l) => l['id'] == id));
    }
    if (mine.every((i) => has.contains(markOf(i)))) return;
    (_other[p] ??= []).addAll(mine);
  }

  /// Adds the version put aside, from the side other than [top], on one
  /// layer of its own. False when there's none.
  bool _addOther(SyncSide top, List<Map<String, Object?>> layers) {
    if (_other.isEmpty) return false;
    final id = AnnotationLayer.keptId(
      contentKey({
        'score': uid,
        for (final e in _other.entries)
          e.key: [for (final i in e.value) markOf(i)],
      }),
    );
    for (final MapEntry(key: p, value: items) in _other.entries) {
      (_out[p] ??= []).addAll([
        for (final i in items)
          if (i is Map) {...i.cast<String, Object?>(), 'l': id} else i,
      ]);
    }
    if (!layers.any((l) => l['id'] == id)) {
      final side = _of(top.other);
      layers.add({
        'id': id,
        'name': keptLayerName(side.value?.by ?? side.name, now),
      });
    }
    return true;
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

/// Whether two versions of a score's annotations hold the same.
bool sameInk(SectionValue? a, SectionValue? b) =>
    mapEquals(a?.inkKeys ?? const {}, b?.inkKeys ?? const {});

/// Whether writing [source] over [target] would lose marks the target got
/// since the last sync ([was], as in [InkMerge]); where that isn't known,
/// marks newer than the source's.
bool losesNewerInk(
  SectionValue? target,
  SectionValue? source,
  String? Function(String key) was,
) {
  if (target == null) return false;
  final newer = target.at.isAfter(source?.at ?? DateTime.utc(1970));
  final from = inkPagesOf(source?.data);
  for (final e in inkPagesOf(target.data).entries) {
    final old = was(e.key);
    if (old == null ? !newer : target.inkKeys[e.key] == old) continue;
    final has = marksOf(from[e.key] ?? const []);
    if (e.value.any((i) => !has.contains(markOf(i)))) return true;
  }
  return false;
}
