import 'package:encore_sheets/core/sample_data/sample_library.dart';
import 'package:encore_sheets/features/reader/annotation/annotation_session.dart';
import 'package:encore_sheets/features/reader/annotation/ink/ink_canvas.dart';
import 'package:encore_sheets/features/reader/annotation/ink/ink_model.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../helpers/localized_app.dart';

void main() {
  setUp(() {
    Library.shared = Library.sample();
    ScoreInk.clearCache();
    InkCanvas.stylusSeen = false;
  });

  testWidgets('a finger double tap undoes its dots and stops annotating', (
    tester,
  ) async {
    final ink = ScoreInk.of(3);
    var exits = 0;
    final session = AnnotationSession()..onDoubleTap = () => exits++;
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
    ink.add(
      0,
      const InkItem(
        kind: InkKind.pen,
        layer: 0,
        color: Color(0xFF111111),
        width: 2,
        points: [Offset(0.1, 0.1)],
      ),
    );
    final before = ink.checkpoint();

    Future<void> tap(int id, Duration at, PointerDeviceKind kind) async {
      for (final e in <PointerEvent>[
        PointerAddedEvent(kind: kind, position: c, pointer: id, device: id),
        PointerDownEvent(
          pointer: id,
          device: id,
          kind: kind,
          position: c,
          timeStamp: at,
        ),
        PointerUpEvent(
          pointer: id,
          device: id,
          kind: kind,
          position: c,
          timeStamp: at + const Duration(milliseconds: 60),
        ),
      ]) {
        await tester.sendEventToBinding(e);
      }
      await tester.pump();
    }

    await tap(1, Duration.zero, PointerDeviceKind.touch);
    await tap(2, const Duration(milliseconds: 200), PointerDeviceKind.touch);
    expect(exits, 1);
    expect(ink.checkpoint(), before);
    expect(ink.on(0), hasLength(1));

    // Two quick pen taps are two dots.
    await tap(3, const Duration(seconds: 2), PointerDeviceKind.stylus);
    await tap(4, const Duration(milliseconds: 2200), PointerDeviceKind.stylus);
    expect(exits, 1);
  });
}
