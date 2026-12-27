import 'dart:convert';
import 'dart:ui' show Rect;

import 'package:flutter/foundation.dart';

import '../../../../core/library/library.dart';
import '../../../../core/pdf/page_shape.dart';
import '../../../../core/storage/app_storage.dart';
import '../layers/annotation_layer.dart';
import '../layers/shared_layers.dart';
import '../stamps/carried_images.dart';
import 'ink_item.dart';
import 'ink_json.dart';

export 'ink_item.dart';
export 'ink_style.dart';

part 'ink_steps.dart';

/// The ink on every page of one score ([of]), with undo and redo, and the
/// layers that belong to that score alone. Saved as `ink/<id>` after every
/// change.
class ScoreInk extends ChangeNotifier {
  ScoreInk._(this.id);

  /// Loaded ink, least recently asked for first.
  static final _all = <int, ScoreInk>{};

  /// How many scores' ink stays loaded when nothing uses it.
  static const _keep = 24;

  static ScoreInk of(int id) {
    final had = _all.remove(id);
    if (had != null) return _all[id] = had;
    final ink = ScoreInk._(id);
    final json = AppStorage.read('ink/$id');
    if (json != null) ink._read(json);
    _all[id] = ink;
    _evict(keep: ink);
    return ink;
  }

  /// Forgets the least recently used ink beyond [_keep] that nothing
  /// holds: not drawn anywhere (no listeners) and never edited here (undo).
  /// Not [keep], which was just asked for.
  static void _evict({required ScoreInk keep}) {
    var over = _all.length - _keep;
    if (over <= 0) return;
    for (final ink in [..._all.values]) {
      if (over <= 0) break;
      if (identical(ink, keep) ||
          ink.hasListeners ||
          ink._undo.isNotEmpty ||
          ink._redo.isNotEmpty) {
        continue;
      }
      _all.remove(ink.id);
      over--;
    }
  }

  /// Page 0's ink for score [id]'s cover: the loaded ink if there is
  /// some, else a light copy that reads that page alone (kept up to date
  /// as the score's ink is edited here).
  static ScoreInk cover(int id) {
    if (_all[id] case final ink?) return ink;
    final had = _covers.remove(id);
    if (had != null) return _covers[id] = had;
    final ink = ScoreInk._(id);
    final page = AppStorage.readInkPage(id, 0);
    ink._read({'0': ?page, 'layers': AppStorage.readInkLayers(id)});
    _covers[id] = ink;
    if (_covers.length > _keepCovers) {
      for (final c in [..._covers.values]) {
        if (_covers.length <= _keepCovers) break;
        if (!c.hasListeners) _covers.remove(c.id);
      }
    }
    return ink;
  }

  static final _covers = <int, ScoreInk>{};
  static const _keepCovers = 200;

  /// Forgets loaded ink: sync or a restore wrote behind it. Ink in use that
  /// is as it's saved stays, with its undo steps; not with [everything]:
  /// another library took the place of this one, and its scores may have the
  /// same ids.
  static void clearCache({bool everything = false}) {
    final had = [..._all.values];
    _all.clear();
    _covers.clear();
    if (everything || !AppStorage.persistent) return;
    for (final ink in had) {
      if (ink.hasListeners && ink._asSaved) _all[ink.id] = ink;
    }
  }

  /// A score window, which changes no ink itself: takes in what the main app
  /// saved behind the ink on screen.
  static void readAgain() {
    _all.removeWhere((_, ink) => !ink.hasListeners);
    _covers.removeWhere((_, ink) => !ink.hasListeners);
    for (final ink in [..._all.values]) {
      if (!ink._asSaved) ink._takeIn(AppStorage.read('ink/${ink.id}'));
    }
    for (final ink in [..._covers.values]) {
      ink._takeIn({
        '0': ?AppStorage.readInkPage(ink.id, 0),
        'layers': AppStorage.readInkLayers(ink.id),
      });
    }
  }

  void _takeIn(Map<String, Object?>? saved) {
    pages.clear();
    _read(saved ?? const {});
    notifyListeners();
  }

  /// What's saved is this ink.
  bool get _asSaved {
    final saved = ScoreInk._(id).._read(AppStorage.read('ink/$id') ?? const {});
    String all(ScoreInk i) {
      final j = i.toJson();
      return jsonEncode({
        for (final k in [...j.keys]..sort()) k: j[k],
      });
    }

    return all(saved) == all(this);
  }

  /// Forgets score [id]'s loaded ink: the score is gone, or its ink was
  /// written behind this.
  static void forget(int id) {
    _all.remove(id);
    _covers.remove(id);
  }

  final int id;

  /// Each page's width over height (0-based), once the score is open. Null
  /// again when its pages change, until it is opened as it is then.
  double Function(int page)? aspectOf;

  /// Page [page]'s width over height (0-based); Letter until known.
  double aspectOn(int page) => aspectOf?.call(page) ?? letterAspect;

  /// Items on each 0-based page, oldest first.
  final Map<int, List<InkItem>> pages = {};

  /// The layers only this score has, top first (the Layers list's This
  /// score). Change them through `ScoreLayers` and `LayerMoves`, which
  /// save them.
  final List<AnnotationLayer> ownLayers = [];

  /// [ownLayers] changed since they were last saved.
  bool _layersChanged = false;

  /// Takes in pages and layers as saved ([toJson]). A layer that has since
  /// become a shared one (here or on another device) isn't this score's.
  void _read(Map<String, Object?> json) {
    inkFromJson(pages, json);
    ownLayers
      ..clear()
      ..addAll([
        for (final l in AnnotationLayer.listFromJson(json['layers']))
          if (SharedLayers.byId(l.id) == null) l,
      ]);
  }

  /// Puts [l] among this score's own layers, at [at] from the top. Saved
  /// with the next ink, or by [saveLayers].
  void addOwnLayer(AnnotationLayer l, {int at = 0}) {
    ownLayers.insert(at.clamp(0, ownLayers.length), l);
    _layersChanged = true;
  }

  /// Saves this score with its layers as they are now, and repaints.
  void saveLayers() => _save();

  /// Ids of the scores that may have ink on layer [layer]: those saved
  /// with some, and any whose ink is loaded.
  static Set<int> mayUse(int layer) => {
    ..._all.keys,
    ...AppStorage.scoresWithInkOn(layer),
  };

  /// Whether any ink here is on [layer], or with [undone], any that undo
  /// or redo would bring back.
  bool usesLayer(int layer, {bool undone = false}) => [
    ...pages.values,
    if (undone)
      for (final e in [..._undo, ..._redo])
        for (final p in e.parts) ...[p.before, p.after],
  ].any((items) => items.any((i) => i.layer == layer));

  /// Moves ink from each layer in [ids] to the one it maps to, in what
  /// undo would bring back too. Not an undo step, and not saved by itself.
  void relabel(Map<int, int> ids) {
    if (ids.isEmpty) return;
    List<InkItem> put(List<InkItem> items) => [
      for (final i in items)
        if (ids[i.layer] case final to?) i.onLayer(to) else i,
    ];
    pages.updateAll((_, items) => put(items));
    for (final steps in [_undo, _redo]) {
      for (final (n, e) in [...steps].indexed) {
        if (e.other != null) continue;
        final also = e.also;
        steps[n] = _Edit(
          e.page,
          put(e.before),
          put(e.after),
          step: e.step,
          also: also == null
              ? null
              : _Edit(also.page, put(also.before), put(also.after)),
        );
      }
    }
  }

  final List<_Edit> _undo = [];
  final List<_Edit> _redo = [];

  List<InkItem> on(int page) => pages[page] ?? const [];

  bool get canUndo => _undo.isNotEmpty;
  bool get canRedo => _redo.isNotEmpty;
  bool get isEmpty => pages.values.every((l) => l.isEmpty);

  /// Replaces page [page]'s items with [items], as one undoable step. With
  /// [join] the change folds into the last step if it was on this page,
  /// so one eraser drag undoes in one go.
  void setPage(int page, List<InkItem> items, {bool join = false}) {
    final last = _undo.lastOrNull;
    if (join &&
        last != null &&
        last.other == null &&
        last.also == null &&
        last.page == page) {
      _undo.removeLast();
      _undo.add(_Edit(page, last.before, [...items], step: last.step));
    } else {
      _undo.add(_Edit(page, [...on(page)], [...items]));
    }
    _redo.clear();
    _put({page: items});
  }

  /// Moves ink from page [from], which keeps [kept], to page [to], which
  /// then has [now]: one undoable step.
  void moveAcross(int from, List<InkItem> kept, int to, List<InkItem> now) {
    _undo.add(
      _Edit(
        from,
        [...on(from)],
        [...kept],
        also: _Edit(to, [...on(to)], [...now]),
      ),
    );
    _redo.clear();
    _put({from: kept, to: now});
  }

  void add(int page, InkItem item) => setPage(page, [...on(page), item]);

  /// Puts [step], a change to something other than the ink that has just
  /// been made, among the undo steps.
  void addStep(OtherStep step) {
    _undo.add(_Edit(step.page, const [], const [], other: step));
    _redo.clear();
    notifyListeners();
  }

  /// Takes back the last step; returns where, or null with none.
  InkChange? undo() {
    while (_undo.isNotEmpty) {
      final e = _undo.removeLast();
      // Nothing left of it to undo: on to the step before.
      if (e.other case final o? when !o.undo()) continue;
      _redo.add(e);
      return _stepped(e, (p) => p.before, e);
    }
    notifyListeners();
    return null;
  }

  /// Does the last undone step again; returns where, or null with none.
  InkChange? redo() {
    while (_redo.isNotEmpty) {
      final e = _redo.removeLast();
      if (e.other case final o? when !o.redo()) continue;
      _undo.add(e);
      return _stepped(e, (p) => p.after, e.also ?? e);
    }
    notifyListeners();
    return null;
  }

  /// Leaves the pages of [e] as [now] says. Of a move across pages, the
  /// change shown is [seen]'s.
  InkChange _stepped(
    _Edit e,
    List<InkItem> Function(_Edit part) now,
    _Edit seen,
  ) {
    if (e.other case final o?) {
      notifyListeners();
      return (page: o.page, spot: o.spot);
    }
    _put({for (final p in e.parts) p.page: now(p)});
    return _changeOf(seen);
  }

  /// Forgets every undo and redo step: the pages they were on changed.
  void forgetSteps() {
    _undo.clear();
    _redo.clear();
    notifyListeners();
  }

  /// Stands for the last step taken, to know it again; null with none.
  Object? get lastStep => _undo.lastOrNull?.step;

  /// Puts back what step [step] took off its page, under what was drawn
  /// there since, as a step of its own. Nothing when it was undone already.
  void takeBackRemoval(Object? step) {
    final e = _undo.where((e) => e.step == step).firstOrNull;
    if (e == null) return;
    final kept = Set<InkItem>.identity()
      ..addAll(e.after)
      ..addAll(on(e.page));
    final back = [
      for (final i in e.before)
        if (!kept.contains(i)) i,
    ];
    if (back.isNotEmpty) setPage(e.page, [...back, ...on(e.page)]);
  }

  InkChange _changeOf(_Edit e) {
    final before = Set<InkItem>.identity()..addAll(e.before);
    final after = Set<InkItem>.identity()..addAll(e.after);
    final aspect = aspectOn(e.page);
    Rect? spot;
    for (final i in before.difference(after).union(after.difference(before))) {
      final b = i.boundsOn(aspect);
      spot = spot?.expandToInclude(b) ?? b;
    }
    return (page: e.page, spot: spot);
  }

  /// Steps taken since [mark] (a [checkpoint]); for Discard changes.
  int checkpoint() => _undo.length;

  /// Undoes back to [mark] and forgets those steps.
  void revertTo(int mark) {
    while (_undo.length > mark) {
      undo();
    }
    _redo.clear();
    notifyListeners();
  }

  /// Removes every item on [layer] (all pages), as one step per page.
  void clearLayer(int layer) {
    for (final p in [...pages.keys]) {
      final kept = [
        for (final i in on(p))
          if (i.layer != layer) i,
      ];
      if (kept.length != on(p).length) setPage(p, kept);
    }
  }

  /// Repaints (after layers are shown, hidden or renamed).
  void touch() => notifyListeners();

  /// Repaints every score's ink, for a change to a layer they share.
  static void touchAll() {
    for (final ink in [..._all.values, ..._covers.values]) {
      ink.touch();
    }
  }

  /// Copies every item on layer [from] onto layer [to].
  void copyLayer(int from, int to) {
    for (final p in [...pages.keys]) {
      final copies = [
        for (final i in on(p))
          if (i.layer == from) i.onLayer(to),
      ];
      if (copies.isNotEmpty) setPage(p, [...on(p), ...copies]);
    }
  }

  /// Layer [layer]'s ink, for sharing as a `.encorelayer` file, in
  /// fractions of each page. Without what's on pages from [pages] on.
  Map<String, Object?> exportLayer(int layer, String name, {int? pages}) => {
    'format': 'encorelayer',
    'version': 2,
    'name': name,
    'pages': packStampImages(
      inkToJson({
        for (final e in this.pages.entries)
          if (pages == null || e.key < pages)
            e.key: [
              for (final i in e.value)
                if (i.layer == layer) i,
            ],
      }),
    ),
  };

  /// Adds a shared layer's ink (see [exportLayer]) onto layer [layer].
  void importLayer(Map<String, Object?> json, int layer) {
    final read = <int, List<InkItem>>{};
    inkFromJson(
      read,
      unpackStampImages(((json['pages'] as Map?) ?? const {}).cast()),
    );
    for (final e in read.entries) {
      setPage(e.key, [...on(e.key), for (final i in e.value) i.onLayer(layer)]);
    }
  }

  /// As saved.
  Map<String, Object?> toJson() => {
    if (ownLayers.isNotEmpty) 'layers': _layersJson(),
    ...inkToJson(pages),
  };

  List<Object?> _layersJson() => [for (final l in ownLayers) l.toJson()];

  /// Puts back every page's ink as [json] ([toJson]) has it, e.g. undoing
  /// a page edit. Clears undo, like [remapPages].
  void restore(Map<String, Object?> json) {
    aspectOf = null;
    pages.clear();
    _read(json);
    _undo.clear();
    _redo.clear();
    _save();
    notifyListeners();
  }

  /// Moves page indexes after a page edit: [order] lists, for each new
  /// page, the old page it came from (null for an inserted page).
  void remapPages(List<int?> order) {
    aspectOf = null;
    final old = Map.of(pages);
    pages.clear();
    for (final (i, from) in order.indexed) {
      if (from != null && old[from] != null) pages[i] = old[from]!;
    }
    _undo.clear();
    _redo.clear();
    _save();
  }

  void _put(Map<int, List<InkItem>> changed) {
    pages.addAll(changed);
    // Layers not saved yet go with the ink that's on them.
    _save(_layersChanged ? null : [...changed.keys]);
  }

  /// Page [page] as saved (null: no ink).
  Object? _pageJson(int page) => inkToJson({page: on(page)})['$page'];

  /// Saves the [changed] pages (all of them when null), as JSON built
  /// when the save happens.
  void _save([List<int>? changed]) {
    if (changed == null) {
      _layersChanged = false;
      AppStorage.write('ink/$id', toJson());
    } else {
      AppStorage.writeParts(
        'ink/$id',
        whole: toJson,
        part: (k) => k == 'layers' ? _layersJson() : _pageJson(int.parse(k)),
        keys: [for (final p in changed) '$p'],
      );
    }
    // A cover showing page 0 from its own copy.
    if (_covers[id] case final c? when !identical(c, this)) {
      if (changed == null || changed.contains(0)) {
        c.pages
          ..clear()
          ..addAll({0: ?pages[0]});
        c.ownLayers
          ..clear()
          ..addAll(ownLayers);
        c.notifyListeners();
      }
    }
    // The library marks scores with ink.
    final s = Library.shared.tryById(id);
    if (s != null && s.annotated == isEmpty) {
      Library.shared.update(s.copyWith(annotated: !isEmpty));
    }
    notifyListeners();
  }
}
