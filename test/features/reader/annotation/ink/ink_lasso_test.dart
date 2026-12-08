import 'package:encore_sheets/core/sample_data/sample_library.dart';
import 'package:encore_sheets/features/reader/annotation/annotation_session.dart';
import 'package:encore_sheets/features/reader/annotation/drawing_presets.dart';
import 'package:encore_sheets/features/reader/annotation/ink/ink_canvas.dart';
import 'package:encore_sheets/features/reader/annotation/ink/ink_lasso.dart';
import 'package:encore_sheets/features/reader/annotation/ink/ink_model.dart';
import 'package:encore_sheets/features/reader/annotation/rail/tool_settings.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../helpers/localized_app.dart';

InkItem _stroke(List<Offset> pts) => InkItem(
  kind: InkKind.pen,
  layer: 0,
  color: const Color(0xFF111111),
  width: 2,
  points: pts,
);

/// A square loop from 0.2 to 0.6 on both axes.
const _loop = [
  Offset(0.2, 0.2),
  Offset(0.6, 0.2),
  Offset(0.6, 0.6),
  Offset(0.2, 0.6),
];

void main() {
  test('a point is inside a loop only within its outline', () {
    expect(insideLoop(const Offset(0.4, 0.4), _loop), isTrue);
    expect(insideLoop(const Offset(0.7, 0.4), _loop), isFalse);
    expect(insideLoop(const Offset(0.4, 0.1), _loop), isFalse);
  });

  test('a lasso takes a stroke with any point inside it', () {
    final half = _stroke(const [Offset(0.5, 0.5), Offset(0.9, 0.9)]);
    final out = _stroke(const [Offset(0.7, 0.7), Offset(0.9, 0.9)]);
    expect(lassoTakes(half, _loop, 0.77), isTrue);
    expect(lassoTakes(out, _loop, 0.77), isFalse);
    expect(lassoTakes(half, _loop.take(2).toList(), 0.77), isFalse);
  });

  group('on the canvas', () {
    setUp(() {
      Library.shared = Library.sample();
      ScoreInk.clearCache();
      InkCanvas.stylusSeen = false;
      AnnotationSession.presets
        ..clear()
        ..addAll(startingPresets());
      ToolSettings.shared.fromJson(const {'lasso': true});
    });

    testWidgets('Select with Lasso picks the ink drawn around', (tester) async {
      final ink = ScoreInk.of(3)
        ..setPage(0, [
          _stroke(const [Offset(0.4, 0.4), Offset(0.45, 0.42)]),
          _stroke(const [Offset(0.9, 0.9), Offset(0.95, 0.92)]),
        ]);
      final session = AnnotationSession()
        ..tool = AnnotationTool.select
        ..ink = ink;
      await tester.pumpWidget(
        LocalizedApp(
          home: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: 400,
              height: 500,
              child: InkCanvas(session: session, ink: ink, page: 0),
            ),
          ),
        ),
      );
      final o = tester.getTopLeft(find.byType(InkCanvas));
      Offset at(double x, double y) => o + Offset(x * 400, y * 500);
      const id = 3;
      const kind = PointerDeviceKind.stylus;
      final path = [at(0.3, 0.3), at(0.6, 0.3), at(0.6, 0.6), at(0.3, 0.6)];
      await tester.sendEventToBinding(
        PointerAddedEvent(kind: kind, position: path.first),
      );
      await tester.sendEventToBinding(
        PointerDownEvent(pointer: id, kind: kind, position: path.first),
      );
      for (final p in path.skip(1)) {
        await tester.sendEventToBinding(
          PointerMoveEvent(pointer: id, kind: kind, position: p),
        );
      }
      await tester.pump();
      await tester.sendEventToBinding(
        PointerUpEvent(pointer: id, kind: kind, position: path.last),
      );
      await tester.pump();
      expect(session.inkSelection, {0});
      expect(session.inkPage, 0);
    });
  });
}
