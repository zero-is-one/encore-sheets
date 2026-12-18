import 'package:encore_sheets/core/sample_data/sample_library.dart';
import 'package:encore_sheets/features/reader/annotation/annotation_session.dart';
import 'package:encore_sheets/features/reader/annotation/drawing_presets.dart';
import 'package:encore_sheets/features/reader/annotation/ink/ink_canvas.dart';
import 'package:encore_sheets/features/reader/annotation/ink/ink_hover.dart';
import 'package:encore_sheets/features/reader/annotation/ink/ink_model.dart';
import 'package:encore_sheets/features/reader/annotation/layers/shared_layers.dart';
import 'package:encore_sheets/features/reader/annotation/rail/tool_settings.dart';
import 'package:encore_sheets/features/reader/annotation/stamps/stamps.dart';
import 'package:encore_sheets/features/reader/annotation/stylus/pen_hover.dart';
import 'package:encore_sheets/features/reader/reader_models.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../helpers/localized_app.dart';

late ScoreInk _ink;
late AnnotationSession _s;
late ValueNotifier<Matrix4> _view;
late ValueNotifier<bool> _covered;
var _painted = 0;

const _mouse = PointerDeviceKind.mouse;
const _stylus = PointerDeviceKind.stylus;

/// The page (400 × 500) under [_view], a panel along the top of the window,
/// and (with [_covered]) one over everything.
Future<void> _pump(
  WidgetTester tester, {
  AnnotationTool tool = AnnotationTool.pencil,
}) async {
  _ink = ScoreInk.of(5);
  _s = AnnotationSession()..tool = tool;
  _view = ValueNotifier(Matrix4.identity());
  _covered = ValueNotifier(false);
  await tester.pumpWidget(
    LocalizedApp(
      home: Stack(
        children: [
          Center(
            child: ValueListenableBuilder(
              valueListenable: _view,
              builder: (context, m, child) =>
                  Transform(transform: m, child: child),
              child: SizedBox(
                width: 400,
                height: 500,
                child: CustomPaint(
                  painter: _Counter(),
                  child: ListenableBuilder(
                    listenable: _s,
                    builder: (context, _) =>
                        InkCanvas(session: _s, ink: _ink, page: 0),
                  ),
                ),
              ),
            ),
          ),
          const Positioned(
            left: 0,
            top: 0,
            right: 0,
            height: 100,
            child: ColoredBox(color: Colors.black),
          ),
          ValueListenableBuilder(
            valueListenable: _covered,
            builder: (context, on, _) => on
                ? const Positioned.fill(child: ColoredBox(color: Colors.black))
                : const SizedBox.shrink(),
          ),
        ],
      ),
    ),
  );
}

/// Counts the paints of what's under the canvas.
class _Counter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) => _painted++;

  @override
  bool shouldRepaint(_Counter old) => false;
}

HoverMark? get _mark =>
    (find
                .byWidgetPredicate(
                  (w) => w is CustomPaint && w.painter is HoverPainter,
                )
                .evaluate()
                .single
                .widget
            as CustomPaint)
        .painter
        .let((p) => (p! as HoverPainter).mark.value);

extension<T> on T {
  R let<R>(R Function(T) f) => f(this);
}

/// A pointer of [kind] hovering at [at].
Future<TestPointer> _hover(
  WidgetTester tester,
  Offset at, {
  PointerDeviceKind kind = _mouse,
}) async {
  final p = TestPointer(1, kind, 1);
  await tester.sendEventToBinding(p.addPointer(location: at));
  await tester.sendEventToBinding(p.hover(at));
  await tester.pump();
  addTearDown(() => tester.sendEventToBinding(p.removePointer()));
  return p;
}

Future<void> _move(WidgetTester tester, TestPointer p, Offset to) async {
  await tester.sendEventToBinding(p.hover(to));
  await tester.pump();
}

/// Presses at [at], slides by each of [slide] from there, and lifts.
Future<void> _press(
  WidgetTester tester,
  TestPointer p,
  Offset at, [
  List<Offset> slide = const [],
]) async {
  await tester.sendEventToBinding(p.down(at));
  await tester.pump();
  expect(_mark, isNull, reason: 'gone once it touches');
  for (final by in slide) {
    await tester.sendEventToBinding(p.move(at + by));
  }
  await tester.sendEventToBinding(p.up());
  await tester.pump();
}

void main() {
  setUp(() {
    Library.shared = Library.sample();
    ScoreInk.clearCache();
    InkCanvas.stylusSeen = false;
    StampPrefs.shared.fromJson(const {});
    ToolSettings.shared.fromJson(const {});
    AnnotationSession.presets
      ..clear()
      ..addAll(startingPresets());
  });
  tearDown(SharedLayers.reset);

  // Where on the window to hover: over the page in every view below.
  const spot = Offset(430, 320);
  final views = {
    'fitted': Matrix4.identity(),
    'zoomed in': Matrix4.identity()
      ..translateByDouble(-250, -180, 0, 1)
      ..scaleByDouble(2.5, 2.5, 1, 1),
    'zoomed out': Matrix4.identity()
      ..translateByDouble(100, 100, 0, 1)
      ..scaleByDouble(0.6, 0.6, 1, 1),
  };

  for (final MapEntry(key: name, value: view) in views.entries) {
    testWidgets('$name: the dot is where the pen then draws', (tester) async {
      await _pump(tester);
      _view.value = view;
      await tester.pump();
      final p = await _hover(tester, spot, kind: _stylus);
      final mark = _mark! as PenMark;
      expect(mark.width, _s.pen.width);
      expect(mark.px, closeTo(1 / view.entry(0, 0), 1e-6));
      await _press(tester, p, spot);
      final landed = _ink.on(0).single.points.first;
      expect((landed - mark.at).distance, lessThan(1e-6));
    });

    testWidgets('$name: the stamp lands where its copy was', (tester) async {
      ToolSettings.shared.selectAfterCreate = false;
      await _pump(tester, tool: AnnotationTool.stamps);
      _view.value = view;
      await tester.pump();
      final p = await _hover(tester, spot);
      final ghost = (_mark! as StampMark).ink.single;
      await _press(tester, p, spot);
      final placed = _ink.on(0).single;
      expect(
        (placed.points.single - ghost.points.single).distance,
        lessThan(1e-6),
      );
      expect(placed.width, ghost.width);
      expect(placed.color, ghost.color);
      expect(placed.text, ghost.text);
      // Over the stamp a press would pick it up, not place another.
      expect(_mark, isNull);
    });
  }

  testWidgets('on Night the marks take its tone; ink is saved as picked', (
    tester,
  ) async {
    await _pump(tester);
    _s.tone = Paper.night.inkTone;
    final p = await _hover(tester, spot, kind: _stylus);
    expect((_mark! as PenMark).tone, Paper.night.inkTone);
    await _press(tester, p, spot);
    expect(_ink.on(0).single.color, _s.pen.color);
    _s.update(() => _s.tool = AnnotationTool.stamps);
    await tester.pump();
    await _move(tester, p, spot + const Offset(60, 60));
    expect((_mark! as StampMark).tone, Paper.night.inkTone);
  });

  testWidgets('a page zoomed under a still pointer keeps the dot under it', (
    tester,
  ) async {
    await _pump(tester);
    await _hover(tester, spot);
    final before = _mark!.at;
    _view.value = views['zoomed in']!;
    await tester.pump();
    await tester.pump();
    final box = tester.renderObject<RenderBox>(find.byType(InkCanvas));
    final local = box.globalToLocal(spot);
    expect(_mark!.at, isNot(before));
    expect(_mark!.at.dx, closeTo(local.dx / 400, 1e-6));
    expect(_mark!.at.dy, closeTo(local.dy / 500, 1e-6));
    expect(tester.binding.hasScheduledFrame, isFalse, reason: 'it settles');
  });

  testWidgets('a line drawn with smoothing off keeps its points', (
    tester,
  ) async {
    await _pump(tester);
    _s.pen.smoothing = Smoothing.off;
    final p = await _hover(tester, spot);
    await _press(tester, p, spot, const [Offset(8, 0), Offset(16, 0)]);
    expect(_ink.on(0).single.points, hasLength(3));
  });

  testWidgets('beside the ruler the dot sits on its edge, as the line does', (
    tester,
  ) async {
    await _pump(tester);
    _s.ruler = true;
    // Its lower edge is 10 above the pointer.
    _s.rulerGuide.placeAt(spot - const Offset(0, 54));
    final p = await _hover(tester, spot);
    final mark = _mark!;
    // The dot's top touches it: its middle is half the pen's width below.
    final reach = _s.pen.width / 2 * 400 / 800;
    expect(mark.at.dy, closeTo((spot.dy - 10 + reach - 50) / 500, 1e-6));
    await _press(tester, p, spot);
    final landed = _ink.on(0).single.points.first;
    expect((landed - mark.at).distance, lessThan(1e-6));
  });

  testWidgets('the eraser shows its reach, or nothing when it drags a box', (
    tester,
  ) async {
    await _pump(tester, tool: AnnotationTool.eraser);
    ToolSettings.shared.eraserSize = EraserSize.large;
    final p = await _hover(tester, spot);
    expect((_mark! as EraserMark).reach, EraserSize.large.reach);
    ToolSettings.shared.erase = EraseMode.box;
    await _move(tester, p, spot + const Offset(5, 0));
    expect(_mark, isNull);
  });

  testWidgets('switching tool changes what shows without a move', (
    tester,
  ) async {
    await _pump(tester);
    await _hover(tester, spot);
    expect(_mark, isA<PenMark>());
    _s.switchEraser();
    await tester.pump();
    expect(_mark, isA<EraserMark>());
    for (final t in [
      AnnotationTool.shapes,
      AnnotationTool.text,
      AnnotationTool.select,
    ]) {
      _s.choose(t);
      await tester.pump();
      expect(_mark, isNull, reason: t.name);
    }
  });

  testWidgets('it goes off the page, under a panel, and with the pointer', (
    tester,
  ) async {
    await _pump(tester);
    for (final kind in [_mouse, _stylus, PointerDeviceKind.invertedStylus]) {
      final p = TestPointer(1, kind, 1);
      await tester.sendEventToBinding(p.addPointer(location: spot));
      await _move(tester, p, spot);
      expect(_mark, isNotNull, reason: '$kind');
      await _move(tester, p, const Offset(50, 320));
      expect(_mark, isNull, reason: '$kind beside the page');
      await _move(tester, p, spot);
      expect(_mark, isNotNull);
      await _move(tester, p, const Offset(430, 80));
      expect(_mark, isNull, reason: '$kind over a panel');
      await _move(tester, p, spot);
      await tester.sendEventToBinding(p.removePointer());
      await tester.pump();
      expect(_mark, isNull, reason: '$kind gone');
    }
  });

  testWidgets('something opening over a still pointer hides it', (
    tester,
  ) async {
    await _pump(tester);
    await _hover(tester, spot);
    _covered.value = true;
    await tester.pump();
    await tester.pump();
    expect(_mark, isNull);
  });

  testWidgets('Android: the pen moving out of range hides it', (tester) async {
    await _pump(tester);
    await _hover(tester, spot, kind: _stylus);
    expect(_mark, isNotNull);
    PenHover.shared.notifyListeners();
    expect(_mark, isNull);
  });

  testWidgets('nothing on a hidden layer', (tester) async {
    await _pump(tester);
    final p = await _hover(tester, spot);
    SharedLayers.all.single.visible = false;
    await _move(tester, p, spot + const Offset(5, 0));
    expect(_mark, isNull);
  });

  testWidgets('fingers, and pens the screen only feels, never show it', (
    tester,
  ) async {
    await _pump(tester);
    for (final kind in [PointerDeviceKind.touch, _stylus]) {
      await tester.sendEventToBinding(
        PointerAddedEvent(kind: kind, device: 4, position: Offset.zero),
      );
      // What Flutter makes up before a press.
      await tester.sendEventToBinding(
        PointerHoverEvent(
          kind: kind,
          device: 4,
          position: spot,
          synthesized: true,
        ),
      );
      await tester.pump();
      expect(_mark, isNull);
      final p = TestPointer(9, kind, 4);
      await tester.sendEventToBinding(p.down(spot));
      await tester.sendEventToBinding(p.up());
      await tester.pump();
      expect(_mark, isNull);
      await tester.sendEventToBinding(
        PointerRemovedEvent(kind: kind, device: 4, position: spot),
      );
    }
  });

  testWidgets('a mouse shows it again on lifting; its pointer stays hidden', (
    tester,
  ) async {
    await _pump(tester);
    MouseCursor? cursor() =>
        RendererBinding.instance.mouseTracker.debugDeviceActiveCursor(1);
    final p = await _hover(tester, spot);
    await tester.pump();
    expect(cursor(), SystemMouseCursors.none);
    await tester.sendEventToBinding(p.down(spot));
    await tester.pump();
    expect(_mark, isNull);
    expect(cursor(), SystemMouseCursors.none);
    await tester.sendEventToBinding(p.move(spot + const Offset(30, 0)));
    await tester.sendEventToBinding(p.up());
    await tester.pump();
    expect(_mark, isNotNull);
    _s.choose(AnnotationTool.text);
    await tester.pump();
    await tester.pump();
    expect(cursor(), SystemMouseCursors.basic);
  });

  testWidgets('moving it repaints nothing but itself', (tester) async {
    await _pump(tester);
    final p = await _hover(tester, spot);
    await tester.pump();
    final before = _painted;
    for (var n = 1; n <= 5; n++) {
      await _move(tester, p, spot + Offset(n * 4, n * 3));
    }
    expect(_painted, before);
  });
}
