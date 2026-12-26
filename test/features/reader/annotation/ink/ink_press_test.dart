import 'package:encore_sheets/core/library/library.dart';
import 'package:encore_sheets/features/reader/annotation/annotation_session.dart';
import 'package:encore_sheets/features/reader/annotation/drawing_presets.dart';
import 'package:encore_sheets/features/reader/annotation/ink/ink_canvas.dart';
import 'package:encore_sheets/features/reader/annotation/ink/ink_model.dart';
import 'package:encore_sheets/features/reader/annotation/layers/score_layers.dart';
import 'package:encore_sheets/features/reader/annotation/rail/tool_settings.dart';
import 'package:encore_sheets/features/reader/settings/app_prefs.dart';
import 'package:encore_sheets/features/reader/settings/stylus_actions.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../helpers/localized_app.dart';

InkItem _line(double y, {int layer = 0, double x = 0.2, double w = 0.6}) =>
    InkItem(
      kind: InkKind.pen,
      layer: layer,
      color: const Color(0xFF000000),
      width: 2,
      points: [Offset(x, y), Offset(x + w, y)],
    );

/// What one press on the page does: the side button's Undo, pasting copied
/// ink, and the eraser's Tap and Draw a box.
void main() {
  late ScoreInk ink;
  late AnnotationSession s;

  setUp(() {
    Library.shared = Library.sample();
    ScoreInk.clearCache();
    InkCanvas.stylusSeen = false;
    AnnotationSession.presets
      ..clear()
      ..addAll(startingPresets());
    ToolSettings.shared.fromJson(const {});
    ink = ScoreInk.of(3);
    s = AnnotationSession()..ink = ink;
  });
  tearDown(() => StylusPrefs.shared.fingerDraws = false);

  Future<Rect> pump(
    WidgetTester tester, {
    int page = 0,
    Size size = const Size(400, 500),
  }) async {
    await tester.pumpWidget(
      LocalizedApp(
        home: Center(
          child: SizedBox.fromSize(
            size: size,
            child: InkCanvas(session: s, ink: ink, page: page),
          ),
        ),
      ),
    );
    return tester.getRect(find.byType(InkCanvas));
  }

  testWidgets('the side button set to Undo undoes a step each press', (
    tester,
  ) async {
    final button = StylusPrefs.shared.button;
    StylusPrefs.shared.button = StylusAction.undo;
    addTearDown(() => StylusPrefs.shared.button = button);
    ink
      ..add(0, _line(0.2))
      ..add(0, _line(0.3))
      ..add(0, _line(0.4));
    final r = await pump(tester);
    for (final left in [2, 1, 0]) {
      final pen = await tester.createGesture(
        kind: PointerDeviceKind.stylus,
        buttons: kPrimaryButton | kSecondaryStylusButton,
      );
      await pen.down(r.center);
      await pen.moveBy(const Offset(40, 0));
      await pen.up();
      await tester.pump();
      expect(ink.on(0), hasLength(left));
    }
    expect(ink.canRedo, isTrue);
    expect(s.stylusDown, isFalse);
  });

  testWidgets('only a mouse’s main button draws', (tester) async {
    final button = StylusPrefs.shared.button;
    addTearDown(() => StylusPrefs.shared.button = button);
    ink.add(0, _line(0.5));
    final r = await pump(tester);
    Future<void> press(int buttons) async {
      final mouse = await tester.createGesture(
        kind: PointerDeviceKind.mouse,
        buttons: buttons,
      );
      await mouse.down(r.center);
      await mouse.moveBy(const Offset(40, 0));
      await mouse.up();
      await tester.pump();
    }

    for (final action in [StylusAction.eraser, StylusAction.undo]) {
      StylusPrefs.shared.button = action;
      await press(kMiddleMouseButton);
      await press(kSecondaryMouseButton);
      expect(ink.on(0), hasLength(1));
    }
    await press(kPrimaryMouseButton);
    expect(ink.on(0), hasLength(2));
  });

  testWidgets('the stylus’s eraser end and side button still erase', (
    tester,
  ) async {
    final button = StylusPrefs.shared.button;
    StylusPrefs.shared.button = StylusAction.eraser;
    addTearDown(() => StylusPrefs.shared.button = button);
    final r = await pump(tester);
    for (final (kind, buttons) in [
      (PointerDeviceKind.invertedStylus, kPrimaryButton),
      (PointerDeviceKind.stylus, kPrimaryButton | kSecondaryStylusButton),
    ]) {
      ink.setPage(0, [_line(0.5)]);
      final pen = await tester.createGesture(kind: kind, buttons: buttons);
      await pen.down(r.center);
      await pen.moveBy(const Offset(40, 0));
      await pen.up();
      await tester.pump();
      // Rubbed out in the middle: two ends are left.
      expect(ink.on(0), hasLength(2));
      expect(ink.on(0).where((i) => i.bounds.center.dx == 0.5), isEmpty);
    }
  });

  testWidgets('a palm landing after the eraser end does not stop it', (
    tester,
  ) async {
    ink.add(0, _line(0.5));
    var downs = 0, ups = 0;
    s
      ..onStylusDown = (() => downs++)
      ..onStylusUp = (() => ups++);
    final r = await pump(tester);
    final pen = await tester.createGesture(
      kind: PointerDeviceKind.invertedStylus,
    );
    await pen.down(r.center);
    expect((s.stylusDown, downs), (true, 1));
    final palm = await tester.startGesture(r.center + const Offset(80, 120));
    await pen.moveBy(const Offset(40, 0));
    await pen.up();
    await tester.pump();
    expect((s.stylusDown, ups), (false, 1));
    // Rubbed out in the middle: two ends are left.
    expect(ink.on(0), hasLength(2));
    await palm.up();
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('a box whose page goes before it lifts chooses nothing', (
    tester,
  ) async {
    ink.add(0, _line(0.5));
    s.tool = AnnotationTool.select;
    final r = await pump(tester);
    final press = await tester.startGesture(
      r.topLeft + const Offset(10, 10),
      kind: PointerDeviceKind.stylus,
    );
    await press.moveTo(r.bottomRight - const Offset(10, 10));
    await tester.pump();
    // The pedal turned on into the next piece.
    s.ink = ScoreInk.of(4);
    await tester.pumpWidget(const LocalizedApp(home: SizedBox()));
    await press.up();
    await tester.pump();
    expect(s.inkSelection, isEmpty);
  });

  group('pasting', () {
    setUp(() {
      s
        ..tool = AnnotationTool.select
        ..inkPage = 0;
      ink.aspectOf = (p) => p == 0 ? 0.8 : 1.6;
    });

    testWidgets('on a page of another shape keeps the ink’s shape', (
      tester,
    ) async {
      // 80 × 80 on a page of 400 × 500.
      s.copyInk([
        const InkItem(
          kind: InkKind.pen,
          layer: 0,
          color: Color(0xFF000000),
          width: 2,
          points: [Offset(0.2, 0.2), Offset(0.4, 0.36)],
        ),
      ]);
      final r = await pump(tester, page: 1, size: const Size(640, 400));
      await tester.tapAt(r.center);
      await tester.pump();
      final p = ink.on(1).single.points;
      final d = p.last - p.first;
      expect(d.dx * 640, closeTo(d.dy * 400, 1e-6));
      expect(s.copiedInk, isNull);
    });

    testWidgets('by the page’s corner, some of the ink is on the page', (
      tester,
    ) async {
      // Its box begins on the page, its line only outside it.
      s.copyInk([
        const InkItem(
          kind: InkKind.pen,
          layer: 0,
          color: Color(0xFF000000),
          width: 2,
          points: [Offset(0.5, 0.2), Offset(0.2, 0.5)],
        ),
      ]);
      final r = await pump(tester);
      await tester.tapAt(r.bottomRight - const Offset(8, 8));
      await tester.pump();
      final [a, b] = ink.on(0).single.points;
      final middle = (a + b) / 2;
      expect(middle.dx, inInclusiveRange(0, 1));
      expect(middle.dy, inInclusiveRange(0, 1));
    });

    testWidgets('waits for a clean tap: no resting palm, no pinch', (
      tester,
    ) async {
      s.copyInk([_line(0.2)]);
      final r = await pump(tester);
      InkCanvas.stylusSeen = true;
      await tester.tapAt(r.center);
      expect(ink.on(0), isEmpty);

      InkCanvas.stylusSeen = false;
      final a = await tester.startGesture(r.center, pointer: 11);
      await tester.pump(const Duration(seconds: 1));
      final b = await tester.startGesture(r.center * 1.1, pointer: 12);
      await b.up();
      await a.up();
      expect(ink.on(0), isEmpty);
      expect(s.copiedInk, isNotNull);

      await tester.tapAt(r.center);
      expect(ink.on(0), hasLength(1));
    });

    testWidgets('ink whose layer is hidden goes on the active one', (
      tester,
    ) async {
      final cues = AnnotationLayer('Cues')..visible = false;
      ink.addOwnLayer(cues);
      s.copyInk([_line(0.2, layer: cues.id)]);
      final r = await pump(tester);
      expect(ink.activeLayer.id, isNot(cues.id));
      await tester.tapAt(r.center);
      expect(ink.on(0).single.layer, ink.activeLayer.id);
    });
  });

  testWidgets('the eraser’s Tap erases on a clean lift', (tester) async {
    s.tool = AnnotationTool.eraser;
    ToolSettings.shared.erase = EraseMode.tap;
    ink.add(0, _line(0.5));
    final r = await pump(tester);
    final a = await tester.startGesture(r.center, pointer: 11);
    final b = await tester.startGesture(r.center * 1.1, pointer: 12);
    await b.up();
    await a.up();
    expect(ink.on(0), hasLength(1), reason: 'a pinch');
    final c = await tester.startGesture(r.center, pointer: 13);
    await c.cancel();
    expect(ink.on(0), hasLength(1), reason: 'cancelled');
    await tester.tapAt(r.center);
    expect(ink.on(0), isEmpty);
  });

  testWidgets('the eraser’s box erases nothing when cancelled', (tester) async {
    s.tool = AnnotationTool.eraser;
    ToolSettings.shared.erase = EraseMode.box;
    ink.add(0, _line(0.5));
    final r = await pump(tester);
    final g = await tester.startGesture(r.center - const Offset(100, 60));
    await g.moveBy(const Offset(200, 120));
    await g.cancel();
    await tester.pump();
    expect(ink.on(0), hasLength(1));
  });

  for (final (tool, kind) in [
    (AnnotationTool.text, InkKind.text),
    (AnnotationTool.stamps, InkKind.stamp),
  ]) {
    testWidgets(
      'a cancelled press on placed ink leaves nothing (${tool.name})',
      (tester) async {
        s.tool = tool;
        final item = InkItem(
          kind: kind,
          layer: 0,
          color: const Color(0xFF000000),
          width: 40,
          points: const [Offset(0.4, 0.4)],
          text: kind == InkKind.text ? 'note' : 'smufl:dynamicMF',
        );
        ink.add(0, item);
        final r = await pump(tester);
        final b = item.boundsOn(ink.aspectOn(0)).center;
        final on = r.topLeft + Offset(b.dx * r.width, b.dy * r.height);
        for (final by in [Offset.zero, const Offset(60, 40)]) {
          final g = await tester.startGesture(on);
          expect(s.inkSelection, {0}, reason: 'picked up');
          if (by != Offset.zero) await g.moveBy(by);
          await g.cancel();
          await tester.pump();
          expect(s.textEdit, isNull);
          expect(s.inkSelection, isEmpty);
          expect(ink.on(0).single, same(item));
        }
      },
    );
  }

  testWidgets('the stylus letting a stamp go still says it lifted', (
    tester,
  ) async {
    s.tool = AnnotationTool.stamps;
    ink.add(0, _line(0.1));
    s
      ..inkPage = 0
      ..inkSelection = {0};
    final said = <String>[];
    s
      ..onStylusDown = (() => said.add('down'))
      ..onStylusUp = (() => said.add('up'));
    final r = await pump(tester);
    final pen = await tester.startGesture(
      r.topLeft + Offset(r.width * 0.5, r.height * 0.8),
      kind: PointerDeviceKind.stylus,
    );
    expect(s.inkSelection, isEmpty);
    expect(said, ['down']);
    await pen.up();
    expect(said, ['down', 'up']);
    expect(ink.on(0), hasLength(1));
  });

  testWidgets('ink undone while it is dragged can still be redone', (
    tester,
  ) async {
    for (final tool in [AnnotationTool.select, AnnotationTool.text]) {
      ink
        ..setPage(0, [])
        ..forgetSteps()
        ..setPage(0, [
          const InkItem(
            kind: InkKind.text,
            layer: 0,
            color: Color(0xFF111111),
            width: 80,
            points: [Offset(0.3, 0.4)],
            text: 'dolce',
          ),
        ]);
      s
        ..tool = tool
        ..inkSelection = {};
      final r = await pump(tester);
      final at = ink.on(0).single.boundsOn(0.8).center;
      final g = await tester.startGesture(
        r.topLeft + Offset(at.dx * 400, at.dy * 500),
      );
      await g.moveBy(const Offset(30, 30));
      await tester.pump();
      s.undo();
      await tester.pump();
      expect(ink.on(0), isEmpty);
      await g.up();
      await tester.pump();
      expect(ink.canRedo, isTrue, reason: tool.name);
      s.redo();
      expect(ink.on(0).single.text, 'dolce');
    }
  });

  testWidgets('zoomed in, a small move stays; a finger’s jitter is a tap at '
      'any zoom', (tester) async {
    for (final zoom in [1.0, 4.0]) {
      ink.setPage(0, [_line(0.5)]);
      s
        ..tool = AnnotationTool.select
        ..inkSelection = {};
      await tester.pumpWidget(
        LocalizedApp(
          home: Center(
            child: Transform.scale(
              key: ValueKey(zoom),
              scale: zoom,
              child: SizedBox(
                width: 800,
                height: 600,
                child: InkCanvas(session: s, ink: ink, page: 0),
              ),
            ),
          ),
        ),
      );
      final at = tester.getCenter(find.byType(InkCanvas));
      Future<void> drag(double by) async {
        final g = await tester.startGesture(at);
        await g.moveBy(Offset(by, 0));
        await tester.pump();
        await g.up();
        await tester.pump();
      }

      await drag(3);
      expect(ink.on(0).single.points.first.dx, 0.2, reason: '$zoom');
      expect(s.inkSelection, {0});
      s.inkSelection = {};
      await drag(10);
      expect(
        ink.on(0).single.points.first.dx,
        closeTo(0.2 + 10 / zoom / 800, 1e-6),
        reason: '$zoom',
      );
    }
  });

  testWidgets('Select’s box leaves a line around it that it doesn’t touch', (
    tester,
  ) async {
    const around = InkItem(
      kind: InkKind.pen,
      layer: 0,
      color: Color(0xFF000000),
      width: 2,
      points: [
        Offset(0.1, 0.1),
        Offset(0.9, 0.1),
        Offset(0.9, 0.9),
        Offset(0.1, 0.9),
        Offset(0.1, 0.1),
      ],
    );
    ink.setPage(0, [around, _line(0.5, x: 0.45, w: 0.1)]);
    s.tool = AnnotationTool.select;
    final r = await pump(tester);
    Future<void> box(Offset from, Offset by) async {
      final g = await tester.startGesture(r.topLeft + from);
      await g.moveBy(by);
      await g.up();
      await tester.pump();
    }

    await box(const Offset(150, 200), const Offset(100, 100));
    expect(s.inkSelection, {1});
    // Across the line between its points.
    s.inkSelection = {};
    await box(const Offset(150, 20), const Offset(50, 60));
    expect(s.inkSelection, {0});
  });
}
