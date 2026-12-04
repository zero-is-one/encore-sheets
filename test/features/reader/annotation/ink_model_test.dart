import 'package:encore_sheets/core/pdf/page_shape.dart';
import 'package:encore_sheets/core/sample_data/sample_library.dart';
import 'package:encore_sheets/features/reader/annotation/annotation_session.dart';
import 'package:encore_sheets/features/reader/annotation/ink/ink_json.dart';
import 'package:encore_sheets/features/reader/annotation/ink/ink_model.dart';
import 'package:encore_sheets/features/reader/annotation/ink/ink_shapes.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

InkItem _stroke(double x, {int layer = 0}) => InkItem(
  kind: InkKind.pen,
  layer: layer,
  color: const Color(0xFF111111),
  width: 2,
  points: [Offset(x, 0.1), Offset(x + 0.1, 0.2)],
);

void main() {
  setUp(() {
    Library.shared = Library.sample();
    ScoreInk.clearCache();
  });

  test('add, undo, redo', () {
    final ink = ScoreInk.of(3)..add(0, _stroke(0.1));
    ink.add(0, _stroke(0.3));
    expect(ink.on(0), hasLength(2));
    ink.undo();
    expect(ink.on(0), hasLength(1));
    ink.redo();
    expect(ink.on(0), hasLength(2));
    expect(ink.canRedo, isFalse);
  });

  test('revertTo discards a session', () {
    final ink = ScoreInk.of(3)..add(0, _stroke(0.1));
    final mark = ink.checkpoint();
    ink
      ..add(0, _stroke(0.2))
      ..add(1, _stroke(0.3))
      ..revertTo(mark);
    expect(ink.on(0), hasLength(1));
    expect(ink.on(1), isEmpty);
  });

  test('ink marks the score annotated', () {
    expect(scoreById(3).annotated, isFalse);
    ScoreInk.of(3).add(0, _stroke(0.1));
    expect(scoreById(3).annotated, isTrue);
  });

  test('JSON round trip keeps kind, layer, points and text', () {
    final pages = {
      0: [
        _stroke(0.1, layer: 2),
        const InkItem(
          kind: InkKind.text,
          layer: 1,
          color: Color(0xFFDC2626),
          width: 22,
          points: [Offset(0.5, 0.5)],
          text: 'rit.',
        ),
      ],
    };
    final back = <int, List<InkItem>>{};
    inkFromJson(back, inkToJson(pages));
    expect(back[0]![0].layer, 2);
    expect(back[0]![0].points.last, const Offset(0.2, 0.2));
    expect(back[0]![1].text, 'rit.');
    expect(back[0]![1].kind, InkKind.text);
  });

  test('a layer exported from one score imports onto another', () {
    final a = ScoreInk.of(3)
      ..add(0, _stroke(0.1))
      ..add(0, _stroke(0.2, layer: 1));
    final shared = a.exportLayer(1, 'Fingering');
    final b = ScoreInk.of(4)..importLayer(shared, 7);
    expect(b.on(0), hasLength(1));
    expect(b.on(0).single.layer, 7);
  });

  test('the eraser touches a stroke near its line, not far away', () {
    final s = _stroke(0.1);
    expect(inkTouches(s, const Offset(0.15, 0.15), 0.01, letterAspect), isTrue);
    expect(inkTouches(s, const Offset(0.6, 0.6), 0.01, letterAspect), isFalse);
  });

  test('shapes', () {
    const a = Offset(0.1, 0.1);
    const b = Offset(0.3, 0.2);
    expect(shapePoints(ShapeKind.line, a, b), [a, b]);
    expect(shapePoints(ShapeKind.rectangle, a, b), hasLength(5));
    expect(shapePoints(ShapeKind.crescendo, a, b)[1].dx, 0.1);
  });
}
