import 'package:encore_sheets/features/reader/annotation/annotation_toolbar.dart';
import 'package:encore_sheets/features/reader/annotation/drawing_presets.dart';
import 'package:encore_sheets/features/reader/annotation/rail/rail_prefs.dart';
import 'package:encore_sheets/features/reader/annotation/rail/tool_settings.dart';
import 'package:encore_sheets/features/reader/annotation/toolbar_parts.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../helpers/localized_app.dart';

Future<AnnotationSession> _pump(WidgetTester tester) async {
  final s = AnnotationSession();
  tester.view.physicalSize = const Size(1200, 900);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    LocalizedApp(
      home: Scaffold(
        body: AnnotationToolbarLayer(page: 1, session: s, onDone: () {}),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return s;
}

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);
  setUp(() {
    RailPrefs.shared.fromJson(const {});
    ToolSettings.shared.fromJson(const {});
    AnnotationSession.presets
      ..clear()
      ..addAll(startingPresets());
  });

  testWidgets('only the chosen tool or pen carries the options cue', (
    tester,
  ) async {
    await _pump(tester);
    // The pen in hand.
    expect(find.byType(OptionsCue), findsOneWidget);

    await tester.tap(find.byTooltip('Eraser'));
    await tester.pumpAndSettle();
    expect(find.byType(OptionsCue), findsOneWidget);
    expect(
      find.descendant(
        of: find.byTooltip('Eraser · tap again for options'),
        matching: find.byType(OptionsCue),
      ),
      findsOneWidget,
    );
  });
}
