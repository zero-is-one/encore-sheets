import 'dart:math' as math;

import 'package:encore_sheets/core/sample_data/sample_library.dart';
import 'package:encore_sheets/features/reader/annotation/annotation_session.dart';
import 'package:encore_sheets/features/reader/annotation/drawing_presets.dart';
import 'package:encore_sheets/features/reader/annotation/ink/ink_canvas.dart';
import 'package:encore_sheets/features/reader/annotation/ink/ink_model.dart';
import 'package:encore_sheets/features/reader/annotation/rail/tool_settings.dart';
import 'package:encore_sheets/features/reader/settings/app_prefs.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../helpers/localized_app.dart';

/// Draws one stroke with [kind], the pointer tilted [tilt] radians.
Future<InkItem> _draw(
  WidgetTester tester, {
  PointerDeviceKind kind = PointerDeviceKind.stylus,
  double tilt = math.pi / 3,
  AnnotationTool tool = AnnotationTool.pencil,
}) async {
  final ink = ScoreInk.of(3);
  final session = AnnotationSession()..tool = tool;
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
  final c = tester.getCenter(find.byType(InkCanvas));
  const id = 7;
  final events = <PointerEvent>[
    PointerAddedEvent(kind: kind, position: c),
    PointerDownEvent(
      pointer: id,
      kind: kind,
      position: c,
      tilt: tilt,
      pressure: 0.5,
    ),
    for (var n = 1; n <= 3; n++)
      PointerMoveEvent(
        pointer: id,
        kind: kind,
        position: c + Offset(n * 10, n * 5),
        tilt: tilt,
        pressure: 0.5,
      ),
    PointerUpEvent(pointer: id, kind: kind, position: c + const Offset(30, 15)),
  ];
  for (final e in events) {
    await tester.sendEventToBinding(e);
  }
  await tester.pump();
  return ink.on(0).last;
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
  tearDown(() => StylusPrefs.shared.tilt = false);

  testWidgets('records stylus tilt when Tilt is on', (tester) async {
    StylusPrefs.shared.tilt = true;
    final item = await _draw(tester);
    expect(item.points, hasLength(4));
    expect(item.tilts, hasLength(4));
    expect(item.tilts.first, closeTo(2 / 3, 1e-9));
  });

  testWidgets('ignores tilt when Tilt is off', (tester) async {
    final item = await _draw(tester);
    expect(item.points, hasLength(4));
    expect(item.tilts, isEmpty);
  });

  testWidgets('ignores tilt from a mouse', (tester) async {
    StylusPrefs.shared.tilt = true;
    final item = await _draw(tester, kind: PointerDeviceKind.mouse);
    expect(item.tilts, isEmpty);
  });

  testWidgets('a flat-ended pen highlights and ignores tilt', (tester) async {
    StylusPrefs.shared.tilt = true;
    ToolSettings.shared.pen = AnnotationSession.presets.indexWhere(
      (p) => p.flat,
    );
    final item = await _draw(tester);
    expect(item.kind, InkKind.highlighter);
    expect(item.tilts, isEmpty);
  });
}
