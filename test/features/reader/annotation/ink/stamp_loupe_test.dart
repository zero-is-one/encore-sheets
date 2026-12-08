import 'package:encore_sheets/features/reader/annotation/ink/stamp_loupe.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  const area = Rect.fromLTWH(0, 60, 1000, 700);

  group('placeLoupe', () {
    test('sits above and left of the spot, tail bottom-right', () {
      final p = placeLoupe(const Offset(500, 400), area);
      expect(p.tail, LoupeTail.bottomRight);
      expect(p.box.bottomRight, const Offset(490, 390));
      expect(p.box.size, const Size(loupeBox, loupeBox));
    });

    test('goes right when there is no room on the left', () {
      final p = placeLoupe(const Offset(100, 400), area);
      expect(p.tail, LoupeTail.bottomLeft);
      expect(p.box.bottomLeft, const Offset(110, 390));
    });

    test('goes below when there is no room above (under the top bar)', () {
      final p = placeLoupe(const Offset(500, 150), area);
      expect(p.tail, LoupeTail.topRight);
      expect(p.box.topRight, const Offset(490, 160));
      final q = placeLoupe(const Offset(60, 150), area);
      expect(q.tail, LoupeTail.topLeft);
      expect(q.box.topLeft, const Offset(70, 160));
    });

    test('left-handed prefers the right, unless there is no room', () {
      expect(
        placeLoupe(const Offset(500, 400), area, preferRight: true).tail,
        LoupeTail.bottomLeft,
      );
      expect(
        placeLoupe(const Offset(950, 400), area, preferRight: true).tail,
        LoupeTail.bottomRight,
      );
    });

    test('stays on screen in a tiny window', () {
      const small = Rect.fromLTWH(0, 0, 200, 200);
      final p = placeLoupe(const Offset(100, 100), small);
      expect(small.contains(p.box.topLeft), isTrue);
      expect(p.box.right, lessThanOrEqualTo(small.right));
    });
  });

  test('the shape is a circle with its tail tip at the box corner', () {
    const box = Rect.fromLTWH(0, 0, loupeBox, loupeBox);
    final path = const LoupeShape(LoupeTail.bottomRight).getOuterPath(box);
    final (c, r) = LoupeShape.circleIn(box, LoupeTail.bottomRight);
    expect(r, loupeDiameter / 2);
    expect(c, const Offset(loupeDiameter / 2, loupeDiameter / 2));
    expect(path.contains(c), isTrue);
    // Along the tail, nearly to its tip.
    expect(path.contains(const Offset(loupeBox - 4, loupeBox - 4)), isTrue);
    // The other corners are outside it.
    expect(path.contains(const Offset(loupeBox - 2, 2)), isFalse);
    expect(path.contains(const Offset(2, loupeBox - 2)), isFalse);
  });

  test('the focus keeps clear of the page edges', () {
    const page = Rect.fromLTWH(100, 100, 600, 800);
    const half = loupeDiameter / 2 / loupeMagnification;
    expect(loupeFocus(const Offset(400, 500), page), const Offset(400, 500));
    expect(
      loupeFocus(const Offset(105, 102), page),
      const Offset(100 + half, 100 + half),
    );
    expect(
      loupeFocus(const Offset(700, 900), page),
      const Offset(700 - half, 900 - half),
    );
  });
}
