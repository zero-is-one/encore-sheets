import '../ink/ink_json.dart';
import '../ink/ink_model.dart';
import '../stamps/carried_images.dart';
import 'annotation_layer.dart';
import 'shared_layers.dart';

export 'annotation_layer.dart';
export 'shared_layers.dart';

/// The layers a score's ink can be on: its own, then the shared ones.
extension ScoreLayers on ScoreInk {
  /// Every layer, top first: this score's own are always above the shared
  /// ones. Never empty: a score with none (the last shared layer was
  /// deleted from another score) gets one of its own.
  List<AnnotationLayer> get layers {
    if (ownLayers.isEmpty && SharedLayers.all.isEmpty) {
      // A saved, user-renamable name: kept in English.
      addOwnLayer(AnnotationLayer('Layer 1'));
    }
    return [...ownLayers, ...SharedLayers.all];
  }

  AnnotationLayer? layerById(int id) =>
      layers.where((l) => l.id == id).firstOrNull;

  /// Whether the layer with id [id] is shown here (ink on a deleted layer
  /// isn't).
  bool showsLayer(int id) => layerById(id)?.visible ?? false;

  /// The layer new ink goes on: the one last picked, or where this score
  /// doesn't have that, its top shown layer.
  AnnotationLayer get activeLayer {
    final all = layers;
    return all.where((l) => l.id == SharedLayers.chosen).firstOrNull ??
        all.where((l) => l.visible).firstOrNull ??
        all.first;
  }

  /// Indexes of the [items] on shown layers, in the order they're drawn:
  /// the bottom layer's first, each layer's in the order they were made.
  /// Given [only], the ones on those layers instead, shown or not.
  List<int> drawOrder(List<InkItem> items, {Set<int>? only}) {
    // How high each shown layer is; blended neighbors are level.
    final height = <int, int>{};
    final heights = <int>{};
    var at = 0;
    AnnotationLayer? below;
    for (final l in layers.reversed) {
      if (!(l.blended && (below?.blended ?? false))) at++;
      below = l;
      if (!(only?.contains(l.id) ?? l.visible)) continue;
      height[l.id] = at;
      heights.add(at);
    }
    final shown = [
      for (final (n, i) in items.indexed)
        if (height.containsKey(i.layer)) n,
    ];
    if (heights.length < 2) return shown;
    return shown..sort((a, b) {
      final by = height[items[a].layer]! - height[items[b].layer]!;
      return by != 0 ? by : a - b;
    });
  }

  /// Takes copies of the layers of [from] that the ink here is on (ink
  /// copied from that score), as this score's own under new ids. Not saved
  /// by itself.
  void copyOwnLayers(ScoreInk from) {
    final ids = <int, int>{};
    for (final l in from.ownLayers) {
      if (!usesLayer(l.id)) continue;
      final mine = l.copy();
      addOwnLayer(mine, at: ownLayers.length);
      ids[l.id] = mine.id;
    }
    relabel(ids);
  }

  /// [toPackage] to send to someone else: without the ink on deleted layers,
  /// kept here for undo alone, and without that on pages from [pages] on (a
  /// piece keeps some for pages it no longer shows).
  Map<String, Object?> toShare({int? pages}) {
    final ids = {
      for (final l in [...ownLayers, ...SharedLayers.all]) l.id,
    };
    return _package({
      ...toJson()..removeWhere((k, _) => int.tryParse(k) != null),
      ...inkToJson({
        for (final MapEntry(key: p, value: items) in this.pages.entries)
          if (pages == null || p < pages)
            p: [
              for (final i in items)
                if (ids.contains(i.layer)) i,
            ],
      }),
    });
  }

  /// All of this score's ink, to put back or copy: as saved, with the
  /// pictures its stamps draw and the names of the shared layers it's on,
  /// which may be gone by then.
  Map<String, Object?> toPackage() => _package(toJson());

  Map<String, Object?> _package(Map<String, Object?> ink) => {
    ...packStampImages(ink),
    'shared': [
      for (final l in SharedLayers.all)
        if (usesLayer(l.id)) l.toJson(),
    ],
  };

  /// Puts this score's ink back as [json] ([toPackage]) has it. A shared
  /// layer that was deleted since comes back as this score's own, so the
  /// ink on it shows.
  void restorePackage(Map<String, Object?> json) {
    restore(unpackStampImages({...json}..remove('shared')));
    final ids = <int, int>{};
    for (final l in AnnotationLayer.listFromJson(json['shared'])) {
      if (layerById(l.id) != null) continue;
      final mine = l.copy();
      addOwnLayer(mine, at: ownLayers.length);
      ids[l.id] = mine.id;
    }
    if (ids.isEmpty) return;
    relabel(ids);
    saveLayers();
  }

  /// Takes in the ink and layers of [json] ([toPackage]) on this new
  /// score, and saves them. The layers become this score's own, under new
  /// ids; but a shared layer that's also one here (the same id and name)
  /// stays that. Files from before layers were sent keep their ids.
  void readPackage(Map<String, Object?> json) {
    restore(unpackStampImages({...json}..remove('layers')));
    final ids = <int, int>{};
    for (final l in [
      ...AnnotationLayer.listFromJson(json['layers']),
      for (final l in AnnotationLayer.listFromJson(json['shared']))
        if (SharedLayers.byId(l.id)?.name != l.name) l,
    ]) {
      final mine = l.copy();
      addOwnLayer(mine, at: ownLayers.length);
      ids[l.id] = mine.id;
    }
    relabel(ids);
    saveLayers();
  }
}
