import '../../core/models/score.dart';
import '../reader/annotation/ink/ink_model.dart';
import '../reader/annotation/layers/score_layers.dart';
import '../reader/marks/score_marks.dart';

/// A layer in a [LayerChoice]: its name, the ids of the layers called so (in
/// different scores), and whether the reader hides them all.
typedef LayerRow = ({String name, Set<int> ids, bool hidden});

/// Which markings go on the pages being shared or printed: the layers with
/// marks on them, top first, and the music cut out or pasted. What shows in
/// the reader is on at first. For one share only: it never shows or hides a
/// layer in the reader.
class LayerChoice {
  const LayerChoice._(this.rows, this._visible, this.layers, this.pasted);

  /// The markings in any of [scores]. Layers with the same name in different
  /// scores share a row.
  factory LayerChoice.of(Iterable<Score> scores) {
    final ids = <String, Set<int>>{};
    final visible = <int>{};
    var pasted = false;
    for (final id in {for (final s in scores) s.id}) {
      pasted = pasted || hasPasted(id);
      final ink = ScoreInk.of(id);
      for (final l in ink.layers) {
        if (!ink.usesLayer(l.id)) continue;
        (ids[l.name] ??= {}).add(l.id);
        if (l.visible) visible.add(l.id);
      }
    }
    return LayerChoice._(
      [
        for (final e in ids.entries)
          (name: e.key, ids: e.value, hidden: !e.value.any(visible.contains)),
      ],
      visible,
      visible,
      pasted ? true : null,
    );
  }

  /// Whether music was cut out of score [id]'s pages, or pasted onto them.
  static bool hasPasted(int id) {
    final marks = ScoreMarks.of(id);
    return marks.cuts.isNotEmpty || marks.pastes.isNotEmpty;
  }

  final List<LayerRow> rows;

  /// Ids of the layers shown in the reader.
  final Set<int> _visible;

  /// Ids of the layers to draw.
  final Set<int> layers;

  /// Whether the cut and pasted music goes along; null when there is none.
  final bool? pasted;

  /// There is something to choose.
  bool get offered => rows.isNotEmpty || pasted != null;

  bool ticked(int row) => rows[row].ids.any(layers.contains);

  /// How many can be on, and are.
  int get total => rows.length + (pasted == null ? 0 : 1);
  int get count =>
      [for (var i = 0; i < rows.length; i++) i].where(ticked).length +
      (pasted ?? false ? 1 : 0);

  LayerChoice toggled(int row) => _with(
    ticked(row)
        ? layers.difference(rows[row].ids)
        : layers.union(rows[row].ids),
    pasted,
  );

  LayerChoice withPasted({required bool on}) =>
      _with(layers, pasted == null ? null : on);

  /// What the reader shows, as at first.
  LayerChoice get visible => _with(_visible, pasted == null ? null : true);
  LayerChoice get all =>
      _with({for (final r in rows) ...r.ids}, pasted == null ? null : true);
  LayerChoice get none => _with(const {}, pasted == null ? null : false);

  LayerChoice _with(Set<int> layers, bool? pasted) =>
      LayerChoice._(rows, _visible, layers, pasted);
}
