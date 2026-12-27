import 'package:encore_sheets/core/sample_data/sample_library.dart';
import 'package:encore_sheets/features/reader/annotation/ink/ink_model.dart';
import 'package:encore_sheets/features/reader/annotation/layers/annotation_layer.dart';
import 'package:encore_sheets/features/reader/marks/score_marks.dart';
import 'package:encore_sheets/features/share/layer_choice.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

final _score = sampleScores[1];

/// Adds a layer of this score's own called [name], with a stroke on it.
AnnotationLayer _layer(String name, {bool visible = true, Score? score}) {
  final layer = AnnotationLayer(name, visible: visible);
  ScoreInk.of((score ?? _score).id)
    ..addOwnLayer(layer, at: 99)
    ..add(
      0,
      InkItem(
        kind: InkKind.pen,
        layer: layer.id,
        color: const Color(0xFFFF0000),
        width: 8,
        points: const [Offset(0.1, 0.5), Offset(0.9, 0.5)],
      ),
    );
  return layer;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  void clear() {
    ScoreInk.clearCache();
    ScoreMarks.clearCache();
  }

  setUp(clear);
  tearDown(clear);

  test('only layers with marks count', () {
    ScoreInk.of(_score.id).addOwnLayer(AnnotationLayer('Empty'));
    expect(LayerChoice.of([_score]).offered, isFalse);
    _layer('Mine');
    final choice = LayerChoice.of([_score]);
    expect(choice.offered, isTrue);
    expect((choice.count, choice.total), (1, 1));
  });

  test('shown layers start on; toggling picks what is sent', () {
    final mine = _layer('Mine');
    final teacher = _layer('Teacher', visible: false);
    final first = LayerChoice.of([_score]);
    expect([for (final r in first.rows) r.name], ['Mine', 'Teacher']);
    expect([for (final r in first.rows) r.hidden], [false, true]);
    expect(first.layers, {mine.id});
    expect(first.toggled(0).toggled(1).layers, {teacher.id});
    expect(first.all.layers, {mine.id, teacher.id});
    expect(first.none.layers, isEmpty);
    expect(first.none.visible.layers, {mine.id});
  });

  test('over several scores, layers of the same name are one row', () {
    final one = _layer('Mine');
    final other = _layer('Mine', score: sampleScores[2], visible: false);
    _layer('Teacher');
    final choice = LayerChoice.of([_score, sampleScores[2]]);
    expect(choice.rows, hasLength(2));
    // Shown in one of them.
    expect(choice.rows.first.hidden, isFalse);
    expect(choice.none.toggled(0).layers, {one.id, other.id});
  });

  test('cut music counts as a marking of its own', () {
    ScoreMarks.of(_score.id).cuts.add((page: 0, rect: Rect.zero));
    final choice = LayerChoice.of([_score]);
    expect(choice.pasted, isTrue);
    expect(choice.withPasted(on: false).count, 0);
    expect(choice.none.pasted, isFalse);
  });
}
