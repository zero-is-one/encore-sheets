import 'package:encore_sheets/core/pdf/page_shape.dart';
import 'package:encore_sheets/core/sample_data/sample_library.dart';
import 'package:encore_sheets/features/pages/turn_marks.dart';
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

  test('undo and redo say which page changed, and where', () {
    final ink = ScoreInk.of(3);
    expect(ink.undo(), isNull);
    ink
      ..add(2, _stroke(0.1))
      ..add(2, _stroke(0.6));
    for (final change in [ink.undo()!, ink.redo()!]) {
      expect(change.page, 2);
      // Only the stroke that came or went.
      expect(change.spot!.left, closeTo(0.6, 0.01));
      expect(change.spot!.right, closeTo(0.7, 0.01));
    }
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

  test('the shapes of the pages go once the pages change', () {
    final ink = ScoreInk.of(3)..add(0, _stroke(0.1));
    final saved = ink.toJson();
    for (final change in [
      () => ink.remapPages([1, 0]),
      () => ink.restore(saved),
      () => turnScoreInk(ink, [0], [1], [0.5]),
    ]) {
      ink.aspectOf = (_) => 0.5;
      change();
      expect(ink.aspectOf, isNull);
    }
  });

  test('many scores opened before do not push out the one asked for', () {
    // Each opened in a reader, which gave it its pages' shapes.
    for (var id = 1000; id < 1024; id++) {
      ScoreInk.of(id).aspectOf = (_) => 1;
    }
    final ink = ScoreInk.of(3);
    expect(ScoreInk.of(3), same(ink));
    // Rearranged: what's drawn next goes on the pages as they are now.
    ink.add(0, _stroke(0.1));
    ScoreInk.of(3).remapPages([null, 0]);
    expect(ScoreInk.of(3), same(ink));
    ink.add(0, _stroke(0.5));
    expect(ScoreInk.of(3).on(0), hasLength(1));
    expect(ScoreInk.of(3).on(1), hasLength(1));
  });

  test('ink that is listened to or can be undone stays loaded', () {
    void listener() {}
    final shown = ScoreInk.of(3)..addListener(listener);
    final edited = ScoreInk.of(4)..add(0, _stroke(0.1));
    for (var id = 1000; id < 1040; id++) {
      ScoreInk.of(id);
    }
    expect(ScoreInk.of(3), same(shown));
    expect(ScoreInk.of(4), same(edited));
    shown.removeListener(listener);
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

  test('of a piece, a layer goes without pages it no longer shows', () {
    final a = ScoreInk.of(3)
      ..add(0, _stroke(0.1))
      ..add(2, _stroke(0.2));
    final file = a.exportLayer(a.on(0).single.layer, 'Fingering', pages: 2);
    expect((file['pages']! as Map).keys, ['0']);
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
    expect(shapePoints(ShapeKind.volta, a, b), [
      const Offset(0.1, 0.2),
      a,
      const Offset(0.3, 0.1),
    ]);
  });

  test('the newer shapes stay in the dragged box and close up', () {
    const a = Offset(0.1, 0.1);
    const b = Offset(0.3, 0.2);
    final box = Rect.fromPoints(a, b).inflate(1e-9);
    for (final k in [
      ShapeKind.rounded,
      ShapeKind.pedal,
      ShapeKind.bracket,
      ShapeKind.brace,
      ShapeKind.cut,
      ShapeKind.star,
    ]) {
      expect(shapePoints(k, a, b).every(box.contains), isTrue, reason: '$k');
    }
    // A pedal line dragged flat still turns up at both ends.
    final pedal = shapePoints(ShapeKind.pedal, a, const Offset(0.3, 0.1));
    expect(pedal.first.dy, lessThan(0.1));
    expect(pedal.last.dy, pedal.first.dy);
    final rounded = shapePoints(ShapeKind.rounded, a, b);
    expect(rounded.first, rounded.last);
    final star = shapePoints(ShapeKind.star, a, b);
    expect(star.first, star.last);
    // A curved arrow follows the slur, then draws its head.
    final curved = shapePoints(ShapeKind.curvedArrow, a, b);
    expect(curved.take(33), shapePoints(ShapeKind.slur, a, b));
    expect(curved[34], b);
    // A two-way arrow has heads at both ends.
    final two = shapePoints(ShapeKind.twoWay, a, b);
    expect(two.where((p) => p == a), hasLength(2));
    expect(two.where((p) => p == b), hasLength(2));
    // A slur dragged left to right arches up; right to left, it hangs.
    final up = shapePoints(ShapeKind.slur, a, const Offset(0.3, 0.1));
    expect(up.first, a);
    expect(up[16].dy, lessThan(0.1));
    final down = shapePoints(ShapeKind.slur, const Offset(0.3, 0.1), a);
    expect(down[16].dy, greaterThan(0.1));
  });
}
