import 'package:encore_sheets/core/sample_data/sample_library.dart';
import 'package:encore_sheets/core/theme/ink_colors.dart';
import 'package:encore_sheets/features/reader/annotation/annotation_session.dart';
import 'package:encore_sheets/features/reader/annotation/color/swatch.dart';
import 'package:encore_sheets/features/reader/annotation/drawing_presets.dart';
import 'package:encore_sheets/features/reader/annotation/ink/ink_canvas.dart';
import 'package:encore_sheets/features/reader/annotation/ink/ink_json.dart';
import 'package:encore_sheets/features/reader/annotation/ink/ink_model.dart';
import 'package:encore_sheets/features/reader/annotation/rail/option_controls.dart';
import 'package:encore_sheets/features/reader/annotation/rail/pen_rack.dart';
import 'package:encore_sheets/features/reader/annotation/rail/pen_silhouette_painter.dart';
import 'package:encore_sheets/features/reader/annotation/rail/shape_look.dart';
import 'package:encore_sheets/features/reader/annotation/rail/tool_settings.dart';
import 'package:encore_sheets/features/reader/annotation/toolbar_panels.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../helpers/localized_app.dart';

/// Drags a mouse across the canvas from [from] to [to] (fractions of it)
/// with [tool], and returns page 0's ink.
Future<List<InkItem>> _drag(
  WidgetTester tester,
  AnnotationTool tool, {
  Offset from = const Offset(0.2, 0.2),
  Offset to = const Offset(0.6, 0.4),
  ShapeKind? shape,
}) async {
  final ink = ScoreInk.of(4);
  final session = AnnotationSession()..tool = tool;
  if (shape != null) session.shape = shape;
  await tester.pumpWidget(
    LocalizedApp(
      home: Center(
        child: SizedBox(
          width: 400,
          height: 500,
          child: InkCanvas(session: session, ink: ink, page: 0),
        ),
      ),
    ),
  );
  final box = tester.getRect(find.byType(InkCanvas));
  Offset at(Offset f) => box.topLeft + Offset(f.dx * 400, f.dy * 500);
  final g = await tester.startGesture(at(from), kind: PointerDeviceKind.mouse);
  for (var n = 1; n <= 4; n++) {
    await g.moveTo(at(Offset.lerp(from, to, n / 4)!));
  }
  await g.up();
  await tester.pump();
  return ink.on(0);
}

void main() {
  test('the rail nib grows with the stroke, not one to one', () {
    double nib(double w, PenEnd end) =>
        PenSilhouette.nibWeight(NamedPreset('p', Colors.black, w, 1, end: end));
    expect(nib(1, PenEnd.round), 0);
    expect(nib(100, PenEnd.round), 1);
    expect(nib(2, PenEnd.round), lessThan(nib(2.5, PenEnd.round)));
    // Ten times the width is far less than ten times the nib.
    expect(nib(100, PenEnd.round), lessThan(nib(10, PenEnd.round) * 3));
    // A flat pen's range runs larger.
    expect(nib(14, PenEnd.flat), lessThan(nib(14, PenEnd.round)));
  });

  test('the rail pen redraws when its opacity or size changes', () {
    const solid = PenSilhouettePainter(ink: Colors.red, flat: false);
    expect(
      solid.shouldRepaint(
        const PenSilhouettePainter(ink: Colors.red, flat: false, opacity: .4),
      ),
      isTrue,
    );
    expect(
      solid.shouldRepaint(
        const PenSilhouettePainter(ink: Colors.red, flat: false, weight: .9),
      ),
      isTrue,
    );
    expect(
      solid.shouldRepaint(
        const PenSilhouettePainter(ink: Colors.red, flat: false),
      ),
      isFalse,
    );
  });

  setUp(() {
    Library.shared = Library.sample();
    ScoreInk.clearCache();
    InkCanvas.stylusSeen = false;
    ToolSettings.shared.fromJson(const {});
    AnnotationSession.presets
      ..clear()
      ..addAll(startingPresets());
  });

  test('smoothing evens out a zigzag and keeps the ends', () {
    final pts = [
      for (var n = 0; n < 9; n++) Offset(n / 10, n.isEven ? 0.1 : 0.2),
    ];
    expect(smoothPoints(pts, 0), same(pts));
    final smooth = smoothPoints(pts, Smoothing.high.reach);
    expect(smooth, hasLength(pts.length));
    expect(smooth.first, pts.first);
    expect(smooth.last, pts.last);
    expect((smooth[4].dy - 0.15).abs(), lessThan(0.02));
  });

  test('settings round-trip and clamp sizes to their ranges', () {
    final t = ToolSettings()
      ..pen = 2
      ..shapeLooks = {
        ShapeKind.star: const ShapeLook(
          color: null,
          fill: Color(0xFFFACC15),
          fillOpacity: 0.5,
        ),
        ShapeKind.line: const ShapeLook(
          color: Color(0xFF15803D),
          size: 4.5,
          dashed: true,
        ),
      }
      ..font = 'Lora'
      ..textFill = const Color(0xFFFEF3C7)
      ..autoSize = false
      ..erase = EraseMode.tap
      ..myColors = [const Color(0xFF0E7490), const Color(0xFF7C3AED)]
      ..pickerView = PickerView.sliders;
    final back = ToolSettings()..fromJson(t.toJson());
    expect(back.toJson(), t.toJson());
    expect(back.shapeLooks, t.shapeLooks);
    back.fromJson(const {'textSize': 0, 'shapeSize': 99});
    expect(back.textSize, 1);
    expect(back.shapeLook(ShapeKind.line).size, ShapeLook.sizes.max);
    expect(back.pen, 0);
  });

  test('every shape keeps a style all shapes used to share', () {
    final t = ToolSettings()
      ..fromJson(const {
        'shapeColor': 0xFF2563EB,
        'shapeOpacity': 1.0,
        'shapeSize': 3.0,
      });
    for (final k in ShapeKind.values) {
      expect(t.shapeLook(k).color, const Color(0xFF2563EB), reason: '$k');
      expect(t.shapeLook(k).size, 3, reason: '$k');
    }
    // Never changed: the shapes' own starting styles.
    t.fromJson(const {
      'shapeColor': 0xFFDC2626,
      'shapeOpacity': 1.0,
      'shapeSize': 2.0,
    });
    expect(t.shapeLooks, isEmpty);
    expect(t.shapeLook(ShapeKind.slur).color, InkColors.black);
    expect(t.shapeLook(ShapeKind.rectangle).color, InkColors.red);
  });

  test('saved pens keep their settings', () {
    final pen = NamedPreset(
      'Wide',
      const Color(0xFF15803D),
      30,
      0.5,
      end: PenEnd.flat,
      draws: PenDraws.line,
      dashed: true,
      smoothing: Smoothing.high,
      pressure: false,
    );
    final back = NamedPreset.fromJson(pen.toJson());
    expect(back.toJson(), pen.toJson());
  });

  test('only freehand strokes are dashed', () {
    final p = NamedPreset('p', Colors.black, 2, 1, dashed: true);
    expect(p.dashes, isTrue);
    p.draws = PenDraws.line;
    expect(p.dashes, isFalse);
  });
  test('ink styles are saved and read back', () {
    const style = InkStyle(
      font: 'Oswald',
      bold: true,
      italic: true,
      fill: Color(0xFFDBEAFE),
      border: true,
      lineSpacing: 1.5,
      boxWidth: 200,
    );
    final read = <int, List<InkItem>>{};
    inkFromJson(read, {
      ...inkToJson({
        0: [
          const InkItem(
            kind: InkKind.text,
            layer: 0,
            color: Color(0xFF111111),
            width: 40,
            points: [Offset(0.1, 0.1)],
            text: 'rit.',
            style: style,
          ),
        ],
      }),
    });
    expect(read[0]!.single.style, style);
  });

  testWidgets('a dashed pen with pressure off', (tester) async {
    AnnotationSession.presets.first
      ..dashed = true
      ..pressure = false
      ..width = 60;
    final item = (await _drag(tester, AnnotationTool.pencil)).single;
    expect(item.style.dashed, isTrue);
    expect(item.width, 60);
    expect(item.pressures, isEmpty);
  });

  testWidgets('a flat-ended pen draws a rectangle or a line', (tester) async {
    ToolSettings.shared.pen = 2;
    AnnotationSession.presets[2].draws = PenDraws.box;
    final box = (await _drag(tester, AnnotationTool.pencil)).single;
    expect(box.kind, InkKind.highlighter);
    expect(box.style.box, isTrue);
    expect(box.points, hasLength(2));
    expect(box.bounds.left, closeTo(0.2, 0.01));
    expect(box.bounds.bottom, closeTo(0.4, 0.01));

    AnnotationSession.presets[2].draws = PenDraws.line;
    final line = (await _drag(tester, AnnotationTool.pencil)).last;
    expect(line.style.box, isFalse);
    expect(line.points, hasLength(2));
  });

  testWidgets('a round pen outlines a box and draws a straight line', (
    tester,
  ) async {
    AnnotationSession.presets.first
      ..draws = PenDraws.box
      ..dashed = true;
    final box = (await _drag(tester, AnnotationTool.pencil)).single;
    expect(box.kind, InkKind.pen);
    expect(box.style.box, isFalse);
    expect(box.style.straight, isTrue);
    // Dashes are for freehand strokes only.
    expect(box.style.dashed, isFalse);
    // Around the box and back to the start.
    expect(box.points, hasLength(5));
    expect(box.points.first, box.points.last);
    expect(box.bounds.left, closeTo(0.2, 0.01));
    expect(box.bounds.bottom, closeTo(0.4, 0.01));

    AnnotationSession.presets.first.draws = PenDraws.line;
    final line = (await _drag(tester, AnnotationTool.pencil)).last;
    expect(line.kind, InkKind.pen);
    expect(line.style.straight, isTrue);
    expect(line.points, hasLength(2));
  });

  testWidgets('each tool menu shows its options', (tester) async {
    final s = AnnotationSession();
    Future<void> open(AnnotationTool t) async {
      s.update(() {
        s.tool = t;
        s.optionsOpen = true;
      });
      await tester.pumpWidget(
        LocalizedApp(
          home: Scaffold(
            body: Center(child: ToolbarPanels(session: s, page: 1)),
          ),
        ),
      );
    }

    // The pen strip: three sizes and Edit pens.
    await open(AnnotationTool.pencil);
    for (final l in ['Size 1.5', 'Size 2.5', 'Size 5', 'Edit pens']) {
      expect(find.byTooltip(l), findsOneWidget, reason: l);
    }
    await tester.tap(find.byTooltip('Size 5'));
    expect(AnnotationSession.presets.first.width, 5);
    await tester.tap(find.byTooltip('Edit pens'));
    expect(s.penManagerOpen, isTrue);
    expect(s.optionsOpen, isFalse);

    // Text: the format bar, its popovers one at a time.
    await open(AnnotationTool.text);
    expect(find.text(inkFonts.first), findsOneWidget);
    await tester.tap(find.text(inkFonts.first));
    await tester.pump();
    for (final f in inkFonts.skip(1)) {
      expect(find.text(f), findsOneWidget, reason: f);
    }
    await tester.tap(find.text('Lora'));
    await tester.pump();
    expect(ToolSettings.shared.textLook.font, 'Lora');
    for (final l in ['Bold', 'Italic', 'Alignment', 'Text color', 'Fill']) {
      expect(find.byTooltip(l), findsOneWidget, reason: l);
    }
    await tester.tap(find.byTooltip('Bold'));
    await tester.pump();
    await tester.tap(find.byTooltip('Larger'));
    expect(ToolSettings.shared.textLook.bold, isTrue);
    expect(ToolSettings.shared.textLook.size, 20);
    await tester.tap(find.byTooltip('Border'));
    await tester.pump();
    expect(find.text('Border'), findsOneWidget);
    await tester.tap(find.byTooltip('Spacing and box'));
    await tester.pump();
    expect(find.text('Border'), findsNothing);
    expect(find.text('Line spacing'), findsOneWidget);
    await tester.tap(find.text('Wrap in box'));
    expect(ToolSettings.shared.autoSize, isFalse);
    expect(ToolSettings.shared.textLook.wrap, isTrue);

    await open(AnnotationTool.eraser);
    for (final l in [
      'Drag across',
      'Draw a box',
      'Tap',
      'Rubs out what it passes over',
      'Everything the box touches goes',
      'Takes the whole marking',
      'Clear page',
    ]) {
      expect(find.text(l), findsOneWidget, reason: l);
    }
    await tester.tap(find.bySemanticsLabel('Large'));
    await tester.pump();
    expect(ToolSettings.shared.eraserSize, EraserSize.large);
    expect(
      (ToolSettings()..fromJson(ToolSettings.shared.toJson())).eraserSize,
      EraserSize.large,
    );
    // Size is only for dragging across.
    await tester.tap(find.bySemanticsLabel('Tap'));
    await tester.pump();
    expect(ToolSettings.shared.erase, EraseMode.tap);
    expect(find.bySemanticsLabel('Large'), findsNothing);
    ToolSettings.shared
      ..erase = EraseMode.drag
      ..eraserSize = EraserSize.medium;

    await open(AnnotationTool.shapes);
    for (final l in ['Arrow', 'Star', 'Slur', 'Volta', 'Brace', 'Cross']) {
      expect(find.byTooltip(l), findsOneWidget, reason: l);
    }
    // The sample opens the chosen shape's own style.
    expect(find.text('Rectangle'), findsOneWidget);
    expect(find.text('Size'), findsNothing);
    ShapeLook look(ShapeKind k) => ToolSettings.shared.shapeLook(k);
    await tester.tap(find.text('Change style'));
    await tester.pump();
    await tester.tap(find.byTooltip('More Size'));
    await tester.pump();
    await tester.tap(find.byTooltip('Dashed'));
    await tester.pump();
    expect(look(ShapeKind.rectangle).size, 2.5);
    expect(look(ShapeKind.rectangle).dashed, isTrue);
    expect(look(ShapeKind.ellipse), ShapeLook.starting(ShapeKind.ellipse));
    // An outline is needed until there's a fill, and the other way round.
    expect(find.byTooltip('No outline'), findsNothing);
    expect(find.byTooltip('More Fill opacity'), findsNothing);
    final fills = find.descendant(
      of: find.byType(OptionColorLine).last,
      matching: find.byType(Swatch),
    );
    await tester.tap(fills.first);
    await tester.pump();
    expect(look(ShapeKind.rectangle).fill, penColors.first);
    await tester.tap(find.byTooltip('More Fill opacity'));
    await tester.pump();
    expect(look(ShapeKind.rectangle).fillOpacity, closeTo(0.4, 1e-9));
    await tester.tap(find.byTooltip('No outline'));
    await tester.pump();
    expect(look(ShapeKind.rectangle).color, isNull);
    await tester.tap(find.byTooltip('No fill'));
    await tester.pump();
    expect(look(ShapeKind.rectangle).fill, isNull);
    expect(look(ShapeKind.rectangle).color, InkColors.red);
    // Back on the shapes.
    await tester.tap(find.text('Shapes'));
    await tester.pump();
    await tester.tap(find.byTooltip('Slur'));
    await tester.pump();
    expect(s.shape, ShapeKind.slur);
    // Picked, the options close for drawing it. Open again, they show the
    // chosen shape; a slur has nothing to fill.
    expect(s.optionsOpen, isFalse);
    s.update(() => s.optionsOpen = true);
    await tester.pump();
    expect(find.text('Slur'), findsOneWidget);
    await tester.tap(find.text('Change style'));
    await tester.pump();
    expect(find.text('Size'), findsOneWidget);
    expect(find.text('Fill'), findsNothing);
  });

  testWidgets('shapes draw in their own color and size', (tester) async {
    ToolSettings.shared.shapeLooks = {
      ShapeKind.line: const ShapeLook(color: Color(0xFF2563EB), size: 6),
    };
    // The pen's size doesn't carry over.
    AnnotationSession.presets.first
      ..dashed = true
      ..width = 6;
    final item = (await _drag(
      tester,
      AnnotationTool.shapes,
      shape: ShapeKind.line,
    )).single;
    expect(item.color, const Color(0xFF2563EB));
    expect(item.width, 6);
    // The pen's dashes stay with the pen.
    expect(item.style.dashed, isFalse);
    expect(item.points, [
      for (final p in [const Offset(0.2, 0.2), const Offset(0.6, 0.4)])
        isA<Offset>()
            .having((o) => o.dx, 'dx', closeTo(p.dx, 0.01))
            .having((o) => o.dy, 'dy', closeTo(p.dy, 0.01)),
    ]);
  });

  testWidgets('a shape can be only its fill', (tester) async {
    ToolSettings.shared.shapeLooks = {
      ShapeKind.star: const ShapeLook(color: null, fill: Color(0xFFFACC15)),
    };
    final item = (await _drag(
      tester,
      AnnotationTool.shapes,
      shape: ShapeKind.star,
    )).single;
    expect(item.color.a, 0);
    expect(item.style.fill!.a, closeTo(0.3, 0.01));
    expect(item.shownColor, const Color(0xFFFACC15));
    // Recolored, the fill changes and stays as see-through.
    final blue = item.recoloured(const Color(0xFF2563EB));
    expect(blue.color.a, 0);
    expect(blue.shownColor, const Color(0xFF2563EB));
    expect(blue.style.fill!.a, item.style.fill!.a);
  });

  test('the Shapes tool starts on the rectangle', () {
    expect(AnnotationSession().shape, ShapeKind.rectangle);
  });

  testWidgets('the eraser removes by box or by tap', (tester) async {
    await _drag(tester, AnnotationTool.pencil);
    await _drag(
      tester,
      AnnotationTool.pencil,
      from: const Offset(0.2, 0.8),
      to: const Offset(0.6, 0.9),
    );
    ToolSettings.shared.erase = EraseMode.box;
    final left = await _drag(
      tester,
      AnnotationTool.eraser,
      from: const Offset(0.1, 0.1),
      to: const Offset(0.7, 0.5),
    );
    expect(left, hasLength(1));
    expect(left.single.points.first.dy, closeTo(0.8, 0.01));

    ToolSettings.shared.erase = EraseMode.tap;
    final none = await _drag(
      tester,
      AnnotationTool.eraser,
      from: const Offset(0.6, 0.9),
      to: const Offset(0.6, 0.9),
    );
    expect(none, isEmpty);
  });
}
