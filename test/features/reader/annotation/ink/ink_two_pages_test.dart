import 'package:encore_sheets/core/library/library.dart';
import 'package:encore_sheets/features/reader/annotation/annotation_session.dart';
import 'package:encore_sheets/features/reader/annotation/ink/ink_canvas.dart';
import 'package:encore_sheets/features/reader/annotation/ink/ink_model.dart';
import 'package:encore_sheets/features/reader/annotation/rail/tool_settings.dart';
import 'package:encore_sheets/features/reader/settings/app_prefs.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../helpers/localized_app.dart';

/// Marking up with two pages showing, each a canvas of its own.
void main() {
  late ScoreInk ink;
  late AnnotationSession s;

  setUp(() {
    Library.shared = Library.sample();
    ScoreInk.clearCache();
    InkCanvas.stylusSeen = false;
    ToolSettings.shared.fromJson(const {});
    ink = ScoreInk.of(3);
    s = AnnotationSession()..ink = ink;
  });
  tearDown(() => StylusPrefs.shared.fingerDraws = false);

  const left = Offset(200, 300);
  const right = Offset(600, 300);

  Future<void> pump(WidgetTester tester, {List<int> pages = const [0, 1]}) =>
      tester.pumpWidget(
        LocalizedApp(
          home: Row(
            textDirection: TextDirection.ltr,
            children: [
              for (final p in pages)
                Expanded(
                  key: ValueKey(p),
                  child: InkCanvas(session: s, ink: ink, page: p),
                ),
            ],
          ),
        ),
      );

  /// One finger on each page, sliding apart.
  Future<void> pinch(WidgetTester tester) async {
    final a = await tester.startGesture(left, pointer: 21);
    final b = await tester.startGesture(right, pointer: 22);
    await a.moveBy(const Offset(-40, 0));
    await b.moveBy(const Offset(40, 0));
    await b.up();
    await a.up();
    await tester.pump();
  }

  for (final tool in [
    AnnotationTool.pencil,
    AnnotationTool.stamps,
    AnnotationTool.text,
  ]) {
    testWidgets('a pinch across both pages leaves nothing: ${tool.name}', (
      tester,
    ) async {
      s.tool = tool;
      await pump(tester);
      await pinch(tester);
      expect(ink.on(0), isEmpty);
      expect(ink.on(1), isEmpty);
      expect(s.textEdit, isNull);
      expect(tester.takeException(), isNull);
      // Then each page draws as ever.
      s.tool = AnnotationTool.pencil;
      await tester.dragFrom(left, const Offset(40, 0));
      await tester.dragFrom(right, const Offset(40, 0));
      expect(ink.on(0), hasLength(1));
      expect(ink.on(1), hasLength(1));
    });
  }

  testWidgets('the eraser waits out a pinch across both pages', (tester) async {
    await pump(tester);
    await tester.dragFrom(left, const Offset(40, 0));
    expect(ink.on(0), hasLength(1));
    s.tool = AnnotationTool.eraser;
    await pinch(tester);
    expect(ink.on(0), hasLength(1));
  });

  testWidgets('a stylus writes with a palm on the other page', (tester) async {
    for (final fingerDraws in [false, true]) {
      StylusPrefs.shared.fingerDraws = fingerDraws;
      InkCanvas.stylusSeen = true;
      final before = ink.on(1).length;
      await pump(tester);
      final palm = await tester.startGesture(left, pointer: 31);
      await tester.pump(const Duration(milliseconds: 100));
      final pen = await tester.startGesture(
        right,
        pointer: 32,
        kind: PointerDeviceKind.stylus,
      );
      await pen.moveBy(const Offset(40, 0));
      await pen.up();
      await palm.up();
      expect(ink.on(1), hasLength(before + 1));
    }
  });

  testWidgets('a finger on a page that went no longer counts', (tester) async {
    await pump(tester);
    final a = await tester.startGesture(left, pointer: 41);
    await pump(tester, pages: [1]);
    expect(s.touches.fingers, 0);
    await tester.dragFrom(right, const Offset(40, 0));
    expect(ink.on(1), hasLength(1));
    await a.cancel();
  });

  testWidgets('a stroke the system takes back is not kept', (tester) async {
    await pump(tester);
    final a = await tester.startGesture(left);
    await a.moveBy(const Offset(40, 0));
    await a.cancel();
    expect(ink.on(0), isEmpty);
  });

  testWidgets('the stylus lifting is heard after a finger stopped its eraser', (
    tester,
  ) async {
    StylusPrefs.shared.fingerDraws = true;
    var lifts = 0;
    s
      ..tool = AnnotationTool.eraser
      ..onStylusUp = () => lifts++;
    await pump(tester);
    final pen = await tester.startGesture(
      left,
      pointer: 51,
      kind: PointerDeviceKind.stylus,
    );
    await pen.moveBy(const Offset(40, 0));
    final finger = await tester.startGesture(
      left + const Offset(0, 80),
      pointer: 52,
    );
    await finger.up();
    expect(lifts, 0);
    await pen.up();
    expect(lifts, 1);
  });
}
