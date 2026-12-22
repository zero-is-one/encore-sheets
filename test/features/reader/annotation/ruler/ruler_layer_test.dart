import 'dart:math' as math;

import 'package:encore_sheets/features/reader/annotation/ruler/ruler_guide.dart';
import 'package:encore_sheets/features/reader/annotation/ruler/ruler_layer.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

const _middle = Offset(600, 450);

Future<RulerGuide> _pump(WidgetTester tester, double degrees) async {
  tester.view.physicalSize = const Size(1200, 900);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final ruler = RulerGuide()
    ..placeAt(_middle)
    ..turnTo(degrees * math.pi / 180);
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(body: RulerLayer(ruler: ruler)),
    ),
  );
  return ruler;
}

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  const angles = [0.0, 45, 90, 135, 177, 180, 225, 270, 315];
  const moves = [
    Offset(0, -60), // up
    Offset(0, 60), // down
    Offset(-60, 0), // left
    Offset(60, 0), // right
    Offset(40, -30), // up and right
  ];

  for (final kind in [PointerDeviceKind.touch, PointerDeviceKind.mouse]) {
    for (final turn in angles) {
      testWidgets('${kind.name}: turned $turn°, the ruler follows the drag', (
        tester,
      ) async {
        final ruler = await _pump(tester, turn.toDouble());
        final g = await tester.startGesture(_middle, kind: kind);
        // Past the slop, so the drag has started.
        await g.moveBy(const Offset(0, 30));
        await tester.pump();
        for (final move in moves) {
          final before = ruler.centre!;
          await g.moveBy(move);
          await tester.pump();
          final moved = ruler.centre! - before;
          expect(moved.dx, closeTo(move.dx, 1e-6), reason: '$move');
          expect(moved.dy, closeTo(move.dy, 1e-6), reason: '$move');
        }
        await g.up();
      });
    }
  }

  for (final turn in [0.0, 45, 87, 90, 93, 135, 177, 225, 315]) {
    testWidgets('turned $turn°, the angle label is upright on screen', (
      tester,
    ) async {
      final ruler = await _pump(tester, turn.toDouble());
      final label = tester.renderObject<RenderBox>(
        find.text('${ruler.degrees}°'),
      );
      final toScreen = label.getTransformTo(null);
      final o = MatrixUtils.transformPoint(toScreen, Offset.zero);
      final x = MatrixUtils.transformPoint(toScreen, const Offset(1, 0)) - o;
      final y = MatrixUtils.transformPoint(toScreen, const Offset(0, 1)) - o;
      // Left to right and top to bottom, as on screen.
      expect(x.dx, closeTo(1, 1e-6));
      expect(x.dy, closeTo(0, 1e-6));
      expect(y.dx, closeTo(0, 1e-6));
      expect(y.dy, closeTo(1, 1e-6));
    });
  }

  testWidgets('two fingers turn it between them, with the angle there', (
    tester,
  ) async {
    final ruler = await _pump(tester, 0);
    const middle = Offset(900, 450);
    Offset finger(double degrees, double reach) =>
        middle + Offset.fromDirection(degrees * math.pi / 180, reach);
    final a = await tester.startGesture(finger(0, -100), pointer: 1);
    final b = await tester.startGesture(finger(0, 100), pointer: 2);
    await a.moveTo(finger(1, -100));
    await b.moveTo(finger(1, 100));
    for (final turn in [10.0, 20.0, 30.0]) {
      await a.moveTo(finger(turn, -100));
      await b.moveTo(finger(turn, 100));
      await tester.pump();
      // Both fingers are still on its middle line.
      expect(ruler.offsetOf(finger(turn, -100)).abs(), lessThan(2));
      expect(ruler.offsetOf(finger(turn, 100)).abs(), lessThan(2));
      final label = tester.getCenter(find.text('${ruler.degrees}°'));
      expect((label - middle).distance, lessThan(2));
    }
    await a.up();
    await b.up();
  });

  testWidgets('a ruler left off the screen comes back to its middle, as the '
      'screen turns or it is shown again', (tester) async {
    final ruler = await _pump(tester, 0);
    ruler.placeAt(const Offset(600, 800));
    // Still on a slightly lower screen: it stays.
    tester.view.physicalSize = const Size(1200, 850);
    await tester.pump();
    expect(ruler.centre, const Offset(600, 800));
    tester.view.physicalSize = const Size(1200, 600);
    await tester.pump();
    expect(ruler.centre, const Offset(600, 300));

    // Upright, off the side while hidden.
    ruler
      ..turnTo(math.pi / 2)
      ..placeAt(const Offset(1100, 300));
    await tester.pumpWidget(const SizedBox());
    tester.view.physicalSize = const Size(800, 600);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: RulerLayer(ruler: ruler)),
      ),
    );
    expect(ruler.centre, const Offset(400, 300));
    expect(ruler.degrees, 90);
  });
}
