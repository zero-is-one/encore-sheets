import '../../core/models/score.dart';
import '../reader/annotation/ink/ink_model.dart';
import '../reader/annotation/layers/score_layers.dart';

/// Which layers of markings go on the pages being shared or printed. Holds
/// only the layers with marks on them, top first. The ones shown in the
/// reader start out ticked. For one share only: it never shows or hides a
/// layer in the reader.
class LayerChoice {
  const LayerChoice._(this.rows, this._ticked);

  /// The layers marked on in [score].
  factory LayerChoice.of(Score score) {
    final ink = ScoreInk.of(score.id);
    final marked = [
      for (final l in ink.layers)
        if (ink.usesLayer(l.id)) l,
    ];
    return LayerChoice._(
      [
        for (final l in marked) (name: l.name, ids: {l.id}),
      ],
      {
        for (final l in marked)
          if (l.visible) l.id,
      },
    );
  }

  /// The layers marked on in any of [scores]. Ones with the same name in
  /// different scores share a row.
  factory LayerChoice.ofAll(Iterable<Score> scores) {
    final ids = <String, Set<int>>{};
    final ticked = <int>{};
    for (final s in scores) {
      final one = LayerChoice.of(s);
      for (final r in one.rows) {
        (ids[r.name] ??= {}).addAll(r.ids);
      }
      ticked.addAll(one._ticked);
    }
    return LayerChoice._([
      for (final e in ids.entries) (name: e.key, ids: e.value),
    ], ticked);
  }

  final List<({String name, Set<int> ids})> rows;
  final Set<int> _ticked;

  /// There is something to choose: marks on more than one layer.
  bool get offered => rows.length > 1;

  bool ticked(int row) => rows[row].ids.any(_ticked.contains);

  LayerChoice toggled(int row) => LayerChoice._(
    rows,
    ticked(row)
        ? _ticked.difference(rows[row].ids)
        : _ticked.union(rows[row].ids),
  );

  /// Ids of the layers to draw; null (the layers shown in the reader) when
  /// there was nothing to choose.
  Set<int>? get layers => offered ? _ticked : null;
}
