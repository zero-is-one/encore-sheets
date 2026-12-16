import 'package:encore_sheets/core/sample_data/sample_library.dart';
import 'package:encore_sheets/features/reader/annotation/annotation_session.dart';
import 'package:encore_sheets/features/reader/annotation/drawing_presets.dart';
import 'package:encore_sheets/features/reader/annotation/ink/ink_canvas.dart';
import 'package:encore_sheets/features/reader/annotation/ink/ink_model.dart';
import 'package:encore_sheets/features/reader/annotation/layers/shared_layers.dart';
import 'package:encore_sheets/features/reader/annotation/rail/tool_settings.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../helpers/localized_app.dart';

const _toast = 'This layer is hidden — show it to draw';

/// One stylus stroke across the middle of the canvas, at [at].
Future<void> _stroke(WidgetTester tester, Duration at) async {
  final c = tester.getCenter(find.byType(InkCanvas));
  const kind = PointerDeviceKind.stylus;
  for (final e in <PointerEvent>[
    PointerAddedEvent(kind: kind, position: c),
    PointerDownEvent(pointer: 7, kind: kind, position: c, timeStamp: at),
    for (var n = 1; n <= 3; n++)
      PointerMoveEvent(
        pointer: 7,
        kind: kind,
        position: c + Offset(n * 10, n * 5),
        timeStamp: at,
      ),
    PointerUpEvent(
      pointer: 7,
      kind: kind,
      position: c + const Offset(30, 15),
      timeStamp: at,
    ),
    PointerRemovedEvent(kind: kind, position: c + const Offset(30, 15)),
  ]) {
    await tester.sendEventToBinding(e);
  }
  await tester.pump();
}

void main() {
  setUp(() {
    Library.shared = Library.sample();
    ScoreInk.clearCache();
    InkCanvas.stylusSeen = false;
    AnnotationSession.presets
      ..clear()
      ..addAll(startingPresets());
    ToolSettings.shared.fromJson(const {});
  });
  tearDown(() {
    SharedLayers.reset();
  });

  testWidgets('the active layer hidden: nothing is drawn, a toast says why', (
    tester,
  ) async {
    final layer = SharedLayers.all.single..visible = false;
    final ink = ScoreInk.of(3);
    await tester.pumpWidget(
      LocalizedApp(
        home: Center(
          child: SizedBox(
            width: 400,
            height: 500,
            child: InkCanvas(
              session: AnnotationSession()..tool = AnnotationTool.pencil,
              ink: ink,
              page: 0,
            ),
          ),
        ),
      ),
    );

    await _stroke(tester, const Duration(seconds: 100));
    expect(ink.on(0), isEmpty);
    expect(find.text(_toast), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));
    expect(find.text(_toast), findsNothing);

    // Straight after: no new toast (not on every press).
    await _stroke(tester, const Duration(seconds: 101));
    expect(ink.on(0), isEmpty);
    expect(find.text(_toast), findsNothing);

    // Later on, it says so again.
    await _stroke(tester, const Duration(seconds: 110));
    expect(find.text(_toast), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));

    // Shown again: the pen draws.
    layer.visible = true;
    await _stroke(tester, const Duration(seconds: 120));
    expect(ink.on(0), hasLength(1));
    expect(find.text(_toast), findsNothing);
  });

  testWidgets('the stylus writes beside a resting palm', (tester) async {
    InkCanvas.stylusSeen = true;
    final ink = ScoreInk.of(3);
    await tester.pumpWidget(
      LocalizedApp(
        home: Center(
          child: SizedBox(
            width: 400,
            height: 500,
            child: InkCanvas(
              session: AnnotationSession()..tool = AnnotationTool.pencil,
              ink: ink,
              page: 0,
            ),
          ),
        ),
      ),
    );
    final at = tester.getBottomRight(find.byType(InkCanvas));
    final palm = await tester.startGesture(at - const Offset(20, 20));
    await _stroke(tester, const Duration(seconds: 100));
    expect(ink.on(0), hasLength(1));
    await palm.up();
    await tester.pump(const Duration(seconds: 1));
  });
}
