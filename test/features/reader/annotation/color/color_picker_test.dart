import 'package:encore_sheets/core/sample_data/sample_library.dart';
import 'package:encore_sheets/core/widgets/color_parts.dart';
import 'package:encore_sheets/core/widgets/encore_widgets.dart';
import 'package:encore_sheets/features/reader/annotation/annotation_toolbar.dart';
import 'package:encore_sheets/features/reader/annotation/color/color_picker.dart';
import 'package:encore_sheets/features/reader/annotation/color/color_views.dart';
import 'package:encore_sheets/features/reader/annotation/drawing_presets.dart';
import 'package:encore_sheets/features/reader/annotation/ink/ink_canvas.dart';
import 'package:encore_sheets/features/reader/annotation/ink/ink_model.dart';
import 'package:encore_sheets/features/reader/annotation/rail/tool_settings.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../helpers/localized_app.dart';

Future<AnnotationSession> _pumpPen(WidgetTester tester) async {
  final s = AnnotationSession()
    ..tool = AnnotationTool.pencil
    ..optionsOpen = true;
  tester.view.physicalSize = const Size(1400, 1000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    LocalizedApp(
      home: Scaffold(
        body: AnnotationToolbarLayer(page: 1, session: s, onDone: () {}),
      ),
    ),
  );
  return s;
}

void main() {
  setUp(() {
    Library.shared = Library.sample();
    ScoreInk.clearCache();
    InkCanvas.stylusSeen = false;
    ToolSettings.shared.fromJson(const {});
    AnnotationSession.presets
      ..clear()
      ..addAll(startingPresets());
  });

  test('hex text reads and writes colors', () {
    expect(hexOf(const Color(0xFF0E7490)), '0E7490');
    expect(colorFromHex('#0e7490'), const Color(0xFF0E7490));
    expect(colorFromHex('0E749'), isNull);
    expect(colorFromHex('zzzzzz'), isNull);
  });

  test('My colors keeps the newest first, once each, up to the limit', () {
    final t = ToolSettings();
    for (var n = 0; n < ToolSettings.myColorsMax + 3; n++) {
      t.keepColor(Color(0xFF000000 + n));
    }
    expect(t.myColors, hasLength(ToolSettings.myColorsMax));
    t.keepColor(const Color(0xFF000005));
    expect(t.myColors.first, const Color(0xFF000005));
    expect(t.myColors.where((c) => c == const Color(0xFF000005)), hasLength(1));
    t.forgetColor(const Color(0xFF000005));
    expect(t.myColors, isNot(contains(const Color(0xFF000005))));
  });

  testWidgets('the last swatch opens the picker, which sets the pen', (
    tester,
  ) async {
    final s = await _pumpPen(tester);
    expect(find.byType(ColorGrid), findsNothing);

    // The strip's last swatch opens the pen manager at its picker.
    await tester.tap(find.byTooltip('More colors'));
    await tester.pump();
    expect(s.penManagerOpen, isFalse);
    expect(find.byType(ColorGrid), findsOneWidget);

    final teal = ColorGrid.colors[8 * 3 + 4];
    await tester.tap(find.bySemanticsLabel('#${hexOf(teal)}'));
    await tester.pump();
    // The pen in hand takes it.
    expect(s.pen.color, teal);

    await tester.tap(find.byTooltip('Keep this color'));
    await tester.pump();
    expect(ToolSettings.shared.myColors, [teal]);

    await tester.enterText(
      find.descendant(
        of: find.byType(ColorPicker),
        matching: find.byType(TextField),
      ),
      '7C3AED',
    );
    await tester.pump();
    expect(s.pen.color, const Color(0xFF7C3AED));

    await tester.tap(find.text('Sliders'));
    await tester.pump();
    expect(find.byType(ColorSliders), findsOneWidget);
    expect(ToolSettings.shared.pickerView, PickerView.sliders);

    await tester.tap(
      find.descendant(
        of: find.byType(ColorPicker),
        matching: find.byTooltip('Close'),
      ),
    );
    await tester.pump();
    expect(find.byType(ColorSliders), findsNothing);
  });

  testWidgets('outside and Escape close only the popup', (tester) async {
    final s = await _pumpPen(tester);
    Future<void> open() async {
      await tester.tap(find.byTooltip('More colors'));
      await tester.pump();
      expect(find.byType(ColorPicker), findsOneWidget);
    }

    await open();
    // Pick from page lets taps through to the page.
    await tester.tap(find.byTooltip('Pick from page'));
    await tester.pump();
    expect(s.onPickColor, isNotNull);
    await tester.tapAt(const Offset(1300, 900));
    await tester.pump();
    expect(find.byType(ColorPicker), findsOneWidget);
    await tester.tap(find.byTooltip('Pick from page'));
    await tester.pump();
    await tester.tapAt(const Offset(1300, 900));
    await tester.pump();
    expect(find.byType(ColorPicker), findsNothing);
    expect(s.optionsOpen, isTrue);

    // In the pen manager the settings stay where they are.
    await tester.tap(find.byTooltip('Edit pens'));
    await tester.pump();
    final smoothing = tester.getTopLeft(find.text('Smoothing'));
    await open();
    expect(tester.getTopLeft(find.text('Smoothing')), smoothing);
    expect(find.byTooltip('Pick from page'), findsNothing);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pump();
    expect(find.byType(ColorPicker), findsNothing);
    expect(s.penManagerOpen, isTrue);
    await open();
    await tester.tapAt(const Offset(1300, 900));
    await tester.pump();
    expect(s.penManagerOpen, isTrue);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pump();
    expect(s.penManagerOpen, isFalse);
  });

  testWidgets('the popup stays on screen in any window', (tester) async {
    for (final size in const [
      Size(1024, 768),
      Size(834, 1112),
      Size(390, 780),
      Size(1000, 420),
      Size(700, 360),
    ]) {
      final s = await _pumpPen(tester);
      tester.view.physicalSize = size;
      await tester.pump();
      for (final manager in [false, true]) {
        if (manager) s.openPenManager();
        await tester.pump();
        await tester.tap(find.byTooltip('More colors'));
        await tester.pump();
        final panel = tester.getRect(
          find
              .ancestor(
                of: find.byType(ColorPicker),
                matching: find.byType(FrostedPanel),
              )
              .first,
        );
        expect(
          (Offset.zero & size).expandToInclude(panel),
          Offset.zero & size,
          reason: '$size, manager: $manager',
        );
        expect(tester.takeException(), isNull);
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pump();
      }
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('a shape\'s outline and fill each open the popup', (
    tester,
  ) async {
    final s = await _pumpPen(tester);
    s
      ..shape = ShapeKind.rectangle
      ..choose(AnnotationTool.shapes)
      ..update(() => s.optionsOpen = true);
    await tester.pump();
    await tester.tap(find.text('Change style'));
    await tester.pump();
    Future<void> pick(int swatch, Color c) async {
      await tester.tap(find.byTooltip('More colors').at(swatch));
      await tester.pump();
      await tester.tap(find.bySemanticsLabel('#${hexOf(c)}'));
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump();
      expect(find.byType(ColorPicker), findsNothing);
    }

    final (outline, fill) = (ColorGrid.colors[20], ColorGrid.colors[30]);
    await pick(0, outline);
    await pick(1, fill);
    expect(s.shapeLook.color, outline);
    expect(s.shapeLook.fill, fill);

    // Leaving with Pick from page on ends it.
    await tester.tap(find.byTooltip('More colors').first);
    await tester.pump();
    await tester.tap(find.byTooltip('Pick from page'));
    await tester.pump();
    expect(s.onPickColor, isNotNull);
    s.update(() => s.optionsOpen = false);
    await tester.pump();
    await tester.pump();
    expect(s.onPickColor, isNull);
    expect(find.byType(ColorPicker), findsNothing);
  });

  testWidgets('the text color opens the popup over its options', (
    tester,
  ) async {
    final s = await _pumpPen(tester);
    s
      ..choose(AnnotationTool.text)
      ..update(() => s.optionsOpen = true);
    await tester.pump();
    for (final button in ['Text color', 'Fill']) {
      await tester.tap(find.byTooltip(button));
      await tester.pump();
      await tester.tap(find.byTooltip('More colors'));
      await tester.pump();
      final c = ColorGrid.colors[button == 'Fill' ? 30 : 20];
      await tester.tap(find.bySemanticsLabel('#${hexOf(c)}'));
      await tester.pump();
      expect(find.byType(ColorPicker), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump();
      // Its options are still there.
      expect(find.byTooltip('More colors'), findsOneWidget);
    }
    expect(ToolSettings.shared.textLook.color, ColorGrid.colors[20]);
    expect(ToolSettings.shared.textLook.fill, ColorGrid.colors[30]);
  });

  testWidgets('Pick from page takes the color of ink tapped', (tester) async {
    final ink = ScoreInk.of(4);
    ink.add(
      0,
      const InkItem(
        kind: InkKind.pen,
        layer: 0,
        color: Color(0xFF0E7490),
        width: 4,
        opacity: 1,
        points: [Offset(0.2, 0.5), Offset(0.8, 0.5)],
      ),
    );
    Color? got;
    final s = AnnotationSession()
      ..tool = AnnotationTool.pencil
      ..onPickColor = (c) => got = c;
    await tester.pumpWidget(
      LocalizedApp(
        home: Center(
          child: SizedBox(
            width: 400,
            height: 500,
            child: InkCanvas(session: s, ink: ink, page: 0),
          ),
        ),
      ),
    );
    final box = tester.getRect(find.byType(InkCanvas));
    // Bare paper: nothing taken, still waiting.
    await tester.tapAt(
      box.topLeft + const Offset(200, 50),
      kind: PointerDeviceKind.mouse,
    );
    expect(got, isNull);
    expect(s.onPickColor, isNotNull);

    await tester.tapAt(
      box.topLeft + const Offset(200, 250),
      kind: PointerDeviceKind.mouse,
    );
    await tester.pump();
    expect(got, const Color(0xFF0E7490));
    expect(s.onPickColor, isNull);
    // The tap took a color; it drew nothing.
    expect(ink.on(0), hasLength(1));
  });
}
