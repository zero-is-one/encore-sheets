import 'package:encore_sheets/features/reader/marks/crop_overlay.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _page = Size(400, 600);

/// A crop on page 1, which has no crop yet.
CropDraft _draft() =>
    CropDraft(page: 0, saved: (_) => (rect: CropDraft.initial, angle: 0));

/// The page with crop handles, inside a zoom that competes for one finger,
/// as in the reader.
Widget _host(CropDraft draft) => Directionality(
  textDirection: TextDirection.ltr,
  child: Center(
    child: SizedBox.fromSize(
      size: _page,
      child: InteractiveViewer(child: CropHandles(draft: draft)),
    ),
  ),
);

Offset _topLeftOfPage(WidgetTester tester) =>
    tester.getTopLeft(find.byType(CropHandles));

/// Where the dot for [corner] sits on screen.
Offset _dot(WidgetTester tester, CropDraft draft, Alignment corner) {
  final r = draft.rect;
  final at = corner.withinRect(
    Rect.fromLTRB(
      r.left * _page.width,
      r.top * _page.height,
      r.right * _page.width,
      r.bottom * _page.height,
    ),
  );
  return _topLeftOfPage(tester) + at;
}

void main() {
  testWidgets('the dot follows the finger from the first pixel', (
    tester,
  ) async {
    final draft = _draft();
    await tester.pumpWidget(_host(draft));
    // Grab a little off the dot's centre.
    final start = _dot(tester, draft, Alignment.topLeft) + const Offset(5, 3);
    final g = await tester.startGesture(start);
    var finger = start;
    for (var i = 0; i < 20; i++) {
      finger += const Offset(3, 2);
      await g.moveTo(finger);
      await tester.pump();
      expect(
        _dot(tester, draft, Alignment.topLeft) + const Offset(5, 3),
        offsetMoreOrLessEquals(finger, epsilon: 0.01),
      );
    }
    await g.up();
  });

  testWidgets('several moves in one frame all count', (tester) async {
    final draft = _draft();
    await tester.pumpWidget(_host(draft));
    final start = _dot(tester, draft, Alignment.bottomRight);
    final g = await tester.startGesture(start);
    for (var i = 0; i < 5; i++) {
      await g.moveBy(const Offset(-4, -6));
    }
    await tester.pump();
    expect(
      _dot(tester, draft, Alignment.bottomRight),
      offsetMoreOrLessEquals(start + const Offset(-20, -30), epsilon: 0.01),
    );
    await g.up();
  });

  testWidgets('past the edge it stops, and comes back with the finger', (
    tester,
  ) async {
    final draft = _draft();
    await tester.pumpWidget(_host(draft));
    final start = _dot(tester, draft, Alignment.topLeft);
    final g = await tester.startGesture(start);
    await g.moveBy(const Offset(-200, 0));
    await tester.pump();
    expect(draft.rect.left, 0);
    await g.moveTo(start + const Offset(40, 0));
    await tester.pump();
    expect(
      _dot(tester, draft, Alignment.topLeft),
      offsetMoreOrLessEquals(start + const Offset(40, 0), epsilon: 0.01),
    );
    await g.up();
  });

  testWidgets('two fingers drag two corners', (tester) async {
    final draft = _draft();
    await tester.pumpWidget(_host(draft));
    final a = _dot(tester, draft, Alignment.topLeft);
    final b = _dot(tester, draft, Alignment.bottomRight);
    final ga = await tester.startGesture(a, pointer: 1);
    final gb = await tester.startGesture(b, pointer: 2);
    await ga.moveBy(const Offset(10, 10));
    await gb.moveBy(const Offset(-10, -10));
    await tester.pump();
    expect(
      _dot(tester, draft, Alignment.topLeft),
      offsetMoreOrLessEquals(a + const Offset(10, 10), epsilon: 0.01),
    );
    expect(
      _dot(tester, draft, Alignment.bottomRight),
      offsetMoreOrLessEquals(b + const Offset(-10, -10), epsilon: 0.01),
    );
    await ga.up();
    await gb.up();
  });

  testWidgets('a small box at the edge of the page can be dragged', (
    tester,
  ) async {
    for (final (rect, corner) in [
      (const Rect.fromLTRB(0.4, 0.92, 0.6, 0.97), Alignment.bottomRight),
      (const Rect.fromLTRB(0.02, 0.03, 0.1, 0.08), Alignment.topLeft),
    ]) {
      final draft = CropDraft(page: 0, saved: (_) => (rect: rect, angle: 0));
      await tester.pumpWidget(_host(draft));
      final g = await tester.startGesture(_dot(tester, draft, corner));
      await g.moveBy(const Offset(-6, -6));
      await g.moveBy(const Offset(3, 3));
      await tester.pump();
      expect(tester.takeException(), isNull);
      final at = corner.withinRect(draft.rect);
      expect(at.dy, corner.y > 0 ? 1 : 0);
      await g.up();
    }
  });
}
