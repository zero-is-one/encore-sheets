import 'package:encore_sheets/core/sample_data/sample_library.dart';
import 'package:encore_sheets/features/reader/annotation/annotation_toolbar.dart';
import 'package:encore_sheets/features/reader/annotation/drawing_presets.dart';
import 'package:encore_sheets/features/reader/annotation/ink/ink_model.dart';
import 'package:encore_sheets/features/reader/annotation/rail/pen_rack.dart';
import 'package:encore_sheets/features/reader/annotation/rail/rail_prefs.dart';
import 'package:encore_sheets/features/reader/annotation/rail/tool_settings.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../helpers/localized_app.dart';

void main() {
  final pens = AnnotationSession.presets;
  List<int> starting() => [
    for (final (i, p) in pens.indexed)
      if (p.starts) i,
  ];

  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);
  setUp(() {
    Library.shared = Library.sample();
    ScoreInk.clearCache();
    RailPrefs.shared.fromJson(const {});
    ToolSettings.shared.fromJson(const {});
    pens
      ..clear()
      ..addAll(startingPresets());
  });

  test('markup starts with the starting pen, or the last one used', () {
    ToolSettings.shared.pen = 3;
    AnnotationSession.takeStartingPen();
    expect(AnnotationSession.penIndex, 3);

    AnnotationSession.startWith(pens[0]);
    AnnotationSession.startWith(pens[1]);
    expect(starting(), [1]);
    AnnotationSession.takeStartingPen();
    expect(AnnotationSession.penIndex, 1);
  });

  test('it is saved, stays with its pen when moved, and is not copied', () {
    AnnotationSession.startWith(pens[1]);
    expect(NamedPreset.fromJson(pens[1].toJson()).starts, isTrue);
    expect(NamedPreset.fromJson(pens[0].toJson()).starts, isFalse);
    final s = AnnotationSession()..movePen(1, 3);
    expect(starting(), [3]);
    ToolSettings.shared.pen = 3;
    s.duplicatePen();
    expect(starting(), [3]);
  });

  test('deleted, there is none; undo brings it back unless another is', () {
    AnnotationSession.startWith(pens[1]);
    ToolSettings.shared.pen = 2;
    final hand = pens[2];
    final gone = AnnotationSession.removePen(1)!;
    expect(starting(), isEmpty);
    AnnotationSession.takeStartingPen();
    expect(pens[AnnotationSession.penIndex], same(hand));

    AnnotationSession.restorePen(1, gone);
    expect(starting(), [1]);

    final again = AnnotationSession.removePen(1)!;
    AnnotationSession.startWith(pens[0]);
    AnnotationSession.restorePen(1, again);
    expect(starting(), [0]);
  });

  for (final size in const [Size(360, 640), Size(800, 1100), Size(1200, 800)]) {
    testWidgets('its switch is in the pen manager, its dot on the rail $size', (
      tester,
    ) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final s = AnnotationSession();
      await tester.pumpWidget(
        LocalizedApp(
          home: Scaffold(
            body: AnnotationToolbarLayer(page: 1, session: s, onDone: () {}),
          ),
        ),
      );
      expect(find.byType(StartingPenDot), findsNothing);
      s.openPenManager();
      await tester.pumpAndSettle();
      final line = find.text('Start with this pen');
      await tester.ensureVisible(line);
      await tester.pumpAndSettle();
      expect(find.text('Each time you mark up'), findsOneWidget);
      await tester.tap(line);
      await tester.pumpAndSettle();
      expect(starting(), [0]);
      expect(find.byType(StartingPenDot), findsOneWidget);
      await tester.tap(line);
      await tester.pumpAndSettle();
      expect(starting(), isEmpty);
      expect(tester.takeException(), isNull);
    });
  }
}
