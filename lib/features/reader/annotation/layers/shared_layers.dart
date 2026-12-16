import 'annotation_layer.dart';

/// The layers every score has (the Layers list's Every score), and which
/// layer new ink goes on. Saved with the preferences (`PrefsStore`).
abstract final class SharedLayers {
  /// Top first: the top one is drawn over the others. A new install starts
  /// with one, Performance; saved layers replace it. May be empty.
  static final all = <AnnotationLayer>[defaultLayer()];

  /// It keeps id 0, the old first default, so ink drawn before layers were
  /// ever saved stays on a shown layer.
  static AnnotationLayer defaultLayer() =>
      AnnotationLayer('Performance', id: 0);

  /// Id of the layer last picked, shared or a score's own. Where a score
  /// doesn't have it, `ScoreLayers.activeLayer` picks another.
  static int chosen = 0;

  /// Layers deleted here, which sync doesn't bring back.
  static final deleted = <int>{};

  static AnnotationLayer? byId(int id) =>
      all.where((l) => l.id == id).firstOrNull;

  /// Puts new layer [l] at [at] from the top; above, rather than inside, a
  /// run of blended layers, so those go on drawing as one.
  static void addNew(AnnotationLayer l, {int at = 0}) {
    var i = at.clamp(0, all.length);
    while (i > 0 && i < all.length && all[i - 1].blended && all[i].blended) {
      i--;
    }
    all.insert(i, l);
  }

  /// Adds the layers of another device ([names] by id, top first) that this
  /// one lacks and never deleted. Returns whether there were any.
  static bool adopt(Map<String, String> names) {
    var added = 0;
    for (final MapEntry(key: k, value: name) in names.entries) {
      final id = int.tryParse(k);
      if (id == null || byId(id) != null || deleted.contains(id)) continue;
      addNew(
        AnnotationLayer(name, id: id, visible: !AnnotationLayer.isKept(id)),
        at: added++,
      );
    }
    return added > 0;
  }

  /// As it is on a new install.
  static void reset() {
    all
      ..clear()
      ..add(defaultLayer());
    deleted.clear();
    chosen = 0;
  }

  static Map<String, Object?> toJson() => {
    'layers': [for (final l in all) l.toJson()],
    // Says the layers' `blended` was saved with them.
    'layersOrdered': true,
    'activeLayerId': chosen,
    if (deleted.isNotEmpty) 'deletedLayers': [...deleted],
  };

  /// Takes in the preferences [j]. Ones saved before layers had a drawing
  /// order have them all [AnnotationLayer.blended], and the active layer by
  /// its place in the list.
  static void fromJson(Map<String, Object?> j) {
    if (j['layers'] case final List<Object?> saved) {
      all
        ..clear()
        ..addAll(AnnotationLayer.listFromJson(saved));
      if (j['layersOrdered'] != true) {
        for (final l in all) {
          l.blended = true;
        }
      }
    }
    deleted
      ..clear()
      ..addAll(((j['deletedLayers'] as List?) ?? const []).whereType<int>());
    final at = j['activeLayer'];
    chosen =
        j['activeLayerId'] as int? ??
        (at is int ? all.elementAtOrNull(at < 0 ? 0 : at)?.id : null) ??
        all.firstOrNull?.id ??
        0;
  }
}
