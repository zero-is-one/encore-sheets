import 'package:encore_sheets/core/sample_data/sample_library.dart';
import 'package:encore_sheets/features/reader/annotation/annotation_toolbar.dart';
import 'package:encore_sheets/features/reader/annotation/drawing_presets.dart';
import 'package:encore_sheets/features/reader/annotation/ink/ink_model.dart';
import 'package:encore_sheets/features/reader/annotation/rail/pen_rack.dart';
import 'package:encore_sheets/features/reader/annotation/rail/tool_settings.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../helpers/localized_app.dart';

void main() {
  setUp(() {
    Library.shared = Library.sample();
    ScoreInk.clearCache();
    AnnotationSession.presets
      ..clear()
      ..addAll(startingPresets());
    ToolSettings.shared.fromJson(const {});
  });

  for (final size in [
    const Size(1200, 900),
    const Size(800, 1100),
    const Size(1024, 768),
    const Size(768, 1024),
    const Size(700, 500),
    const Size(600, 400),
    const Size(1366, 1024),
  ]) {
    testWidgets('the pen manager changes pressure, dashed, smoothing $size', (
      tester,
    ) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final session = AnnotationSession()..ink = ScoreInk.of(3);
      await tester.pumpWidget(
        LocalizedApp(
          home: Material(
            child: AnnotationToolbarLayer(
              page: 1,
              session: session,
              onDone: () {},
            ),
          ),
        ),
      );
      // The pen in hand: tap it again for its options.
      final round = AnnotationSession.presets.indexWhere((p) => !p.flat);
      await tester.tap(find.byType(PenSilhouette).at(round));
      await tester.pumpAndSettle();
      if (!session.optionsOpen) {
        await tester.tap(find.byType(PenSilhouette).at(round));
        await tester.pumpAndSettle();
      }
      expect(session.optionsOpen, isTrue);
      await tester.tap(find.byTooltip('Edit pens'));
      await tester.pumpAndSettle();
      expect(session.penManagerOpen, isTrue);
      final p = AnnotationSession.presets[round];

      // In a short window the editor scrolls to show them.
      Future<void> tap(String text) async {
        await tester.ensureVisible(find.text(text));
        await tester.pumpAndSettle();
        await tester.tap(find.text(text));
        await tester.pumpAndSettle();
      }

      final pressure = p.pressure;
      await tap('Pressure');
      expect(p.pressure, !pressure, reason: 'pressure');

      final dashed = p.dashed;
      await tap('Dashed');
      expect(p.dashed, !dashed, reason: 'dashed');

      expect(p.smoothing, isNot(Smoothing.high));
      await tap('High');
      expect(p.smoothing, Smoothing.high, reason: 'smoothing');
      expect(tester.takeException(), isNull);
    });
  }
}
