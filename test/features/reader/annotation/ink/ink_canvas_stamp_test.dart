import 'package:encore_sheets/core/sample_data/sample_library.dart';
import 'package:encore_sheets/features/reader/annotation/annotation_session.dart';
import 'package:encore_sheets/features/reader/annotation/ink/ink_canvas.dart';
import 'package:encore_sheets/features/reader/annotation/ink/ink_model.dart';
import 'package:encore_sheets/features/reader/annotation/ink/stamp_loupe.dart';
import 'package:encore_sheets/features/reader/annotation/stamps/stamps.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../helpers/localized_app.dart';

const _w = 400.0;
const _h = 500.0;

late ScoreInk _ink;
late AnnotationSession _s;
var _pointer = 20;

Future<Rect> _pump(WidgetTester tester) async {
  _ink = ScoreInk.of(5);
  _s = AnnotationSession()
    ..tool = AnnotationTool.stamps
    ..stamp = 'smufl:dynamicMF';
  await tester.pumpWidget(
    LocalizedApp(
      home: Center(
        child: SizedBox(
          width: _w,
          height: _h,
          child: ListenableBuilder(
            listenable: _s,
            builder: (context, _) => InkCanvas(session: _s, ink: _ink, page: 0),
          ),
        ),
      ),
    ),
  );
  return tester.getRect(find.byType(InkCanvas));
}

/// Presses at [from], slides through [path] and lifts at the last point.
Future<void> _stroke(
  WidgetTester tester,
  Offset from, [
  List<Offset> path = const [],
  PointerDeviceKind kind = PointerDeviceKind.touch,
]) async {
  final id = _pointer++;
  final to = path.isEmpty ? from : path.last;
  for (final e in <PointerEvent>[
    PointerAddedEvent(kind: kind, position: from, pointer: id),
    PointerDownEvent(pointer: id, kind: kind, position: from),
    for (final p in path)
      PointerMoveEvent(pointer: id, kind: kind, position: p),
    PointerUpEvent(pointer: id, kind: kind, position: to),
  ]) {
    await tester.sendEventToBinding(e);
  }
  await tester.pump();
}

InkItem _stamp(Offset at, {String id = 'smufl:dynamicMF'}) => InkItem(
  kind: InkKind.stamp,
  layer: 0,
  color: const Color(0xFF111111),
  width: 36,
  points: [at],
  text: id,
);

void main() {
  setUp(() {
    Library.shared = Library.sample();
    ScoreInk.clearCache();
    InkCanvas.stylusSeen = false;
    StampPrefs.shared.fromJson(const {});
  });

  testWidgets('a tap places the stamp when the finger lifts', (tester) async {
    final r = await _pump(tester);
    final id = _pointer++;
    await tester.sendEventToBinding(
      PointerDownEvent(pointer: id, position: r.center),
    );
    await tester.pump();
    expect(_ink.on(0), isEmpty);
    await tester.sendEventToBinding(
      PointerUpEvent(pointer: id, position: r.center),
    );
    await tester.pump();
    expect(_ink.on(0), hasLength(1));
    expect(_ink.on(0).single.points.single, const Offset(0.5, 0.5));
    expect(StampPrefs.shared.recent, ['smufl:dynamicMF']);
  });

  testWidgets('a finger slid lifts a big stamp above it', (tester) async {
    final r = await _pump(tester);
    _s.stamp = 'poco a poco';
    StampPrefs.shared.setSize(StampPrefs.maxSize);
    await _stroke(tester, r.center, [
      r.center + const Offset(15, 0),
      r.center + const Offset(30, 0),
    ]);
    final at = _ink.on(0).single.points.single;
    expect(at.dx, closeTo(0.5 + 30 / _w, 1e-6));
    expect(at.dy, closeTo(0.5 - 56 / _h, 1e-6));
  });

  testWidgets('a finger aiming a small stamp gets the magnifier, no lift', (
    tester,
  ) async {
    final r = await _pump(tester);
    final id = _pointer++;
    await tester.sendEventToBinding(
      PointerDownEvent(pointer: id, position: r.center),
    );
    await tester.pump();
    expect(find.byType(StampLoupe), findsOneWidget);
    await tester.sendEventToBinding(
      PointerMoveEvent(pointer: id, position: r.center + const Offset(30, 0)),
    );
    await tester.pump();
    // It follows the finger.
    final loupe = tester.widget<StampLoupe>(find.byType(StampLoupe));
    expect(loupe.spot.dx, closeTo(r.center.dx + 30, 0.5));
    await tester.sendEventToBinding(
      PointerUpEvent(pointer: id, position: r.center + const Offset(30, 0)),
    );
    await tester.pump();
    expect(find.byType(StampLoupe), findsNothing);
    // Placed right under the fingertip, where the tail pointed.
    final at = _ink.on(0).single.points.single;
    expect(at.dy, closeTo(0.5, 1e-6));
  });

  testWidgets('a second finger hides the magnifier and places nothing', (
    tester,
  ) async {
    final r = await _pump(tester);
    final a = _pointer++;
    final b = _pointer++;
    await tester.sendEventToBinding(
      PointerDownEvent(pointer: a, position: r.center),
    );
    await tester.pump();
    expect(find.byType(StampLoupe), findsOneWidget);
    await tester.sendEventToBinding(
      PointerDownEvent(pointer: b, position: r.center + const Offset(60, 0)),
    );
    await tester.pump();
    expect(find.byType(StampLoupe), findsNothing);
    for (final p in [a, b]) {
      await tester.sendEventToBinding(
        PointerUpEvent(pointer: p, position: r.center),
      );
    }
    await tester.pump();
    expect(_ink.on(0), isEmpty);
  });

  testWidgets('no magnifier for a mouse or a big stamp', (tester) async {
    final r = await _pump(tester);
    final id = _pointer++;
    await tester.sendEventToBinding(
      PointerDownEvent(
        pointer: id,
        position: r.center,
        kind: PointerDeviceKind.mouse,
      ),
    );
    await tester.pump();
    expect(find.byType(StampLoupe), findsNothing);
    await tester.sendEventToBinding(
      PointerUpEvent(
        pointer: id,
        position: r.center,
        kind: PointerDeviceKind.mouse,
      ),
    );
    _s.stamp = 'poco a poco';
    StampPrefs.shared.setSize(StampPrefs.maxSize);
    final t = _pointer++;
    await tester.sendEventToBinding(
      PointerDownEvent(pointer: t, position: r.center),
    );
    await tester.pump();
    expect(find.byType(StampLoupe), findsNothing);
    await tester.sendEventToBinding(
      PointerUpEvent(pointer: t, position: r.center),
    );
  });

  testWidgets('a stylus places right under its tip', (tester) async {
    final r = await _pump(tester);
    await _stroke(tester, r.center, [
      r.center + const Offset(30, 0),
    ], PointerDeviceKind.stylus);
    final at = _ink.on(0).single.points.single;
    expect(at.dy, closeTo(0.5, 1e-6));
  });

  testWidgets('a stamp placed near another lands where it was put', (
    tester,
  ) async {
    final r = await _pump(tester);
    _ink.setPage(0, [_stamp(const Offset(0.3, 0.5))]);
    await _stroke(
      tester,
      r.topLeft + const Offset(0.6 * _w, 0.5 * _h + 4),
      const [],
      PointerDeviceKind.stylus,
    );
    expect(_ink.on(0), hasLength(2));
    expect(_ink.on(0).last.points.single.dy, closeTo(0.5 + 4 / _h, 1e-9));
  });

  testWidgets('tapping a placed stamp chooses it; a tap elsewhere lets go', (
    tester,
  ) async {
    final r = await _pump(tester);
    _ink.setPage(0, [_stamp(const Offset(0.5, 0.5))]);
    await _stroke(tester, r.center);
    expect(_s.inkSelection, {0});
    expect(_ink.on(0), hasLength(1));

    await _stroke(tester, r.topLeft + const Offset(40, 40));
    expect(_s.inkSelection, isEmpty);
    expect(_ink.on(0), hasLength(1));
  });

  testWidgets('dragging the corner grip resizes the chosen stamp', (
    tester,
  ) async {
    final r = await _pump(tester);
    _ink.setPage(0, [_stamp(const Offset(0.5, 0.5))]);
    await _stroke(tester, r.center);
    await tester.pump();
    final b = _ink.on(0).single.bounds;
    final grip = r.topLeft + Offset(b.right * _w + 4, b.bottom * _h + 4);
    final centre = r.topLeft + Offset(b.center.dx * _w, b.center.dy * _h);
    await _stroke(tester, grip, [
      centre + (grip - centre) * 1.5,
      centre + (grip - centre) * 2,
    ]);
    final i = _ink.on(0).single;
    expect(i.width, closeTo(72, 0.5));
    expect(i.points.single.dx, closeTo(0.5, 1e-6));

    // One drag, one undo step.
    _ink.undo();
    expect(_ink.on(0).single.width, 36);
  });

  /// Presses on the grip of a chosen stamp and drags it to twice its size,
  /// the finger still down; [to] drags it to another.
  Future<Future<void> Function(double scale, {bool up})> resizing(
    WidgetTester tester,
  ) async {
    final r = await _pump(tester);
    _ink.setPage(0, [_stamp(const Offset(0.5, 0.5))]);
    await _stroke(tester, r.center);
    final b = _ink.on(0).single.bounds;
    final grip = r.topLeft + Offset(b.right * _w + 4, b.bottom * _h + 4);
    final centre = r.topLeft + Offset(b.center.dx * _w, b.center.dy * _h);
    final finger = await tester.startGesture(grip);
    Future<void> to(double scale, {bool up = false}) async {
      await finger.moveTo(centre + (grip - centre) * scale);
      if (up) await finger.up();
      await tester.pump();
    }

    await to(2);
    return to;
  }

  testWidgets('a resize cut short leaves no preview behind', (tester) async {
    final to = await resizing(tester);
    await tester.pumpWidget(const SizedBox());
    expect(_ink.on(0).single.width, closeTo(72, 0.5));
    // The finger goes on where the page was.
    await to(3, up: true);
    expect(_s.inkPreview.value, isNull);
    expect(tester.takeException(), isNull);
  });

  for (final rebuilt in [true, false]) {
    testWidgets('ink that arrives during a resize stays, '
        '${rebuilt ? 'the page built again' : 'changed in place'}', (
      tester,
    ) async {
      final to = await resizing(tester);
      _ink.add(0, _stamp(const Offset(0.2, 0.2)));
      if (rebuilt) {
        _s.update(() {});
        await tester.pump();
        expect(_s.inkPreview.value, isNull);
      }
      await to(3);
      await to(3, up: true);
      expect(_s.inkPreview.value, isNull);
      expect([for (final i in _ink.on(0)) i.width], [36, 36]);
    });
  }
}
