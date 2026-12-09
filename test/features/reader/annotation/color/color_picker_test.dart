import 'package:encore_sheets/core/sample_data/sample_library.dart';
import 'package:encore_sheets/core/widgets/color_parts.dart';
import 'package:encore_sheets/features/reader/annotation/annotation_toolbar.dart';
import 'package:encore_sheets/features/reader/annotation/color/color_picker.dart';
import 'package:encore_sheets/features/reader/annotation/color/color_views.dart';
import 'package:encore_sheets/features/reader/annotation/drawing_presets.dart';
import 'package:encore_sheets/features/reader/annotation/ink/ink_canvas.dart';
import 'package:encore_sheets/features/reader/annotation/ink/ink_model.dart';
import 'package:encore_sheets/features/reader/annotation/rail/tool_settings.dart';
import 'package:flutter/gestures.dart';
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
    expect(s.penManagerOpen, isTrue);
    expect(s.colorPickerOpen, isTrue);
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
