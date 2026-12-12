import 'package:encore_sheets/core/sample_data/sample_library.dart';
import 'package:encore_sheets/features/reader/annotation/annotation_toolbar.dart';
import 'package:encore_sheets/features/reader/annotation/drawing_presets.dart';
import 'package:encore_sheets/features/reader/annotation/ink/ink_model.dart';
import 'package:encore_sheets/features/reader/annotation/rail/rail_prefs.dart';
import 'package:encore_sheets/features/reader/annotation/rail/tool_settings.dart';
import 'package:encore_sheets/features/reader/annotation/toolbar_parts.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../helpers/localized_app.dart';

const _line = InkItem(
  kind: InkKind.pen,
  layer: 0,
  color: Color(0xFF000000),
  width: 2,
  points: [Offset(0.2, 0.5), Offset(0.8, 0.5)],
);

Future<AnnotationSession> _pump(
  WidgetTester tester, {
  AnnotationSession? session,
}) async {
  final s = session ?? AnnotationSession();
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

/// Whether the rail button named [tooltip] can be tapped.
bool _enabled(WidgetTester tester, String tooltip) =>
    tester
        .widget<ToolbarButton>(
          find.ancestor(
            of: find.byTooltip(tooltip),
            matching: find.byType(ToolbarButton),
          ),
        )
        .onTap !=
    null;

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);
  setUp(() {
    Library.shared = Library.sample();
    ScoreInk.clearCache();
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

  testWidgets('undo and redo are gray until there is a step to take', (
    tester,
  ) async {
    final ink = ScoreInk.of(5);
    await _pump(tester, session: AnnotationSession()..ink = ink);
    expect(_enabled(tester, 'Undo'), isFalse);
    expect(_enabled(tester, 'Redo'), isFalse);

    ink.add(0, _line);
    await tester.pump();
    expect(_enabled(tester, 'Undo'), isTrue);
    expect(_enabled(tester, 'Redo'), isFalse);

    await tester.tap(find.byTooltip('Undo'));
    await tester.pump();
    expect(ink.on(0), isEmpty);
    expect(_enabled(tester, 'Undo'), isFalse);
    expect(_enabled(tester, 'Redo'), isTrue);
  });
}
