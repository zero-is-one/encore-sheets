import 'package:encore_sheets/core/sample_data/sample_library.dart';
import 'package:encore_sheets/features/reader/annotation/annotation_session.dart';
import 'package:encore_sheets/features/reader/annotation/ink/ink_canvas.dart';
import 'package:encore_sheets/features/reader/annotation/ink/ink_model.dart';
import 'package:encore_sheets/features/reader/annotation/ink/ink_shapes.dart';
import 'package:encore_sheets/features/reader/annotation/rail/tool_settings.dart';
import 'package:encore_sheets/features/reader/settings/app_prefs.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../helpers/localized_app.dart';

final _trail = find.byWidgetPredicate(
  (w) => w is CustomPaint && w.painter is EraseTrailPainter,
);

/// A canvas holding one line across the middle of the page, the eraser in
/// hand set to drag across. Returns the page's ink and the canvas's rect.
Future<(ScoreInk, Rect)> _setUp(WidgetTester tester) async {
  final ink = ScoreInk.of(3);
  ink.add(
    0,
    const InkItem(
      kind: InkKind.pen,
      layer: 0,
      color: Color(0xFF000000),
      width: 2,
      points: [Offset(0.2, 0.5), Offset(0.8, 0.5)],
    ),
  );
  final session = AnnotationSession()..tool = AnnotationTool.eraser;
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
  return (ink, tester.getRect(find.byType(InkCanvas)));
}

/// Starts a drag down across the line's middle and stops just past it.
Future<TestGesture> _dragAcross(
  WidgetTester tester,
  Rect r, {
  PointerDeviceKind kind = PointerDeviceKind.touch,
}) async {
  final from = Offset(r.center.dx, r.top + r.height * 0.4);
  final g = await tester.startGesture(from, kind: kind, pointer: 1);
  for (var n = 1; n <= 4; n++) {
    await g.moveBy(Offset(0, r.height * 0.05));
    await tester.pump();
  }
  return g;
}

void main() {
  setUp(() {
    Library.shared = Library.sample();
    ScoreInk.clearCache();
    InkCanvas.stylusSeen = false;
    ToolSettings.shared
      ..fromJson(const {})
      ..erase = EraseMode.drag;
  });
  tearDown(() => StylusPrefs.shared.fingerDraws = false);

  testWidgets('dragging shows a red trail and erases only on lifting', (
    tester,
  ) async {
    final (ink, r) = await _setUp(tester);
    final g = await _dragAcross(tester, r);
    expect(_trail, findsOneWidget);
    expect(ink.on(0), hasLength(1), reason: 'nothing erased yet');
    await g.up();
    await tester.pump();
    expect(_trail, findsNothing);
    expect(ink.on(0), hasLength(2), reason: 'the line is cut in two');
    // One undo brings the whole line back.
    ink.undo();
    expect(ink.on(0), hasLength(1));
  });

  testWidgets('erasing puts the eraser’s options away', (tester) async {
    final (_, r) = await _setUp(tester);
    final session = tester.widget<InkCanvas>(find.byType(InkCanvas)).session
      ..optionsOpen = true;
    final g = await _dragAcross(tester, r);
    expect(session.optionsOpen, isFalse);
    await g.up();
    await tester.pump();
  });

  testWidgets('a second finger cancels the erase', (tester) async {
    final (ink, r) = await _setUp(tester);
    final g = await _dragAcross(tester, r);
    final other = await tester.startGesture(
      r.topLeft + const Offset(20, 20),
      pointer: 2,
    );
    await tester.pump();
    expect(_trail, findsNothing);
    await g.up();
    await other.up();
    await tester.pump();
    expect(ink.on(0), hasLength(1), reason: 'nothing erased');
  });

  testWidgets('a resting palm does not cancel the stylus', (tester) async {
    StylusPrefs.shared.fingerDraws = false;
    final (ink, r) = await _setUp(tester);
    final g = await _dragAcross(tester, r, kind: PointerDeviceKind.stylus);
    final palm = await tester.startGesture(
      r.bottomLeft + const Offset(20, -20),
      pointer: 2,
    );
    await tester.pump();
    expect(_trail, findsOneWidget);
    await palm.up();
    await g.up();
    await tester.pump();
    expect(ink.on(0), hasLength(2));
  });
}
