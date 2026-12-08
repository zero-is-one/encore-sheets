import 'package:encore_sheets/core/sample_data/sample_library.dart';
import 'package:encore_sheets/features/reader/annotation/annotation_toolbar.dart';
import 'package:encore_sheets/features/reader/annotation/drawing_presets.dart';
import 'package:encore_sheets/features/reader/annotation/ink/ink_canvas.dart';
import 'package:encore_sheets/features/reader/annotation/ink/ink_model.dart';
import 'package:encore_sheets/features/reader/annotation/rail/pen_rack.dart';
import 'package:encore_sheets/features/reader/annotation/rail/tool_settings.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../helpers/localized_app.dart';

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

  for (final kind in [
    PointerDeviceKind.mouse,
    PointerDeviceKind.touch,
    PointerDeviceKind.stylus,
  ]) {
    for (final mode in EraseMode.values) {
      testWidgets('pen draws after the eraser $kind $mode', (tester) async {
        tester.view.physicalSize = const Size(1200, 900);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        ToolSettings.shared.erase = mode;
        final ink = ScoreInk.of(3);
        final session = AnnotationSession()..ink = ink;
        await tester.pumpWidget(
          LocalizedApp(
            home: Stack(
              children: [
                Positioned(
                  left: 0,
                  top: 0,
                  width: 600,
                  height: 800,
                  child: ListenableBuilder(
                    listenable: session,
                    builder: (_, _) =>
                        InkCanvas(session: session, ink: ink, page: 0),
                  ),
                ),
                Positioned(
                  left: 600,
                  top: 0,
                  width: 600,
                  height: 900,
                  child: AnnotationToolbarLayer(
                    page: 1,
                    session: session,
                    onDone: () {},
                  ),
                ),
              ],
            ),
          ),
        );
        const c = Offset(200, 300);
        var id = 1;
        Future<void> stroke(Offset from) async {
          id++;
          final g = await tester.startGesture(from, kind: kind, pointer: id);
          for (var n = 1; n <= 4; n++) {
            await g.moveTo(from + Offset(n * 10, n * 5));
            await tester.pump();
          }
          await g.up();
          await tester.pump();
        }

        await stroke(c);
        expect(ink.on(0), hasLength(1));
        await tester.tap(find.byTooltip(RegExp('^Eraser')), kind: kind);
        await tester.pumpAndSettle();
        expect(session.tool, AnnotationTool.eraser);
        await tester.tap(find.byTooltip(RegExp('^Eraser')), kind: kind);
        await tester.pumpAndSettle();
        expect(session.optionsOpen, isTrue);
        await stroke(mode == EraseMode.box ? c - const Offset(10, 10) : c);
        expect(ink.on(0), isEmpty, reason: 'erased');
        await tester.tap(find.byType(PenSilhouette).first, kind: kind);
        await tester.pumpAndSettle();
        expect(session.tool, AnnotationTool.pencil);
        await stroke(c + const Offset(0, 60));
        expect(ink.on(0), hasLength(1), reason: 'drew after eraser');
      });
    }
  }
}
