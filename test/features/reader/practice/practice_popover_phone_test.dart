import 'package:encore_sheets/features/reader/marks/score_marks.dart';
import 'package:encore_sheets/features/reader/practice/audio_tool/audio_panel.dart';
import 'package:encore_sheets/features/reader/practice/metronome_panel.dart';
import 'package:encore_sheets/features/reader/practice/notes/notes_panel.dart';
import 'package:encore_sheets/features/reader/practice/practice_popover.dart';
import 'package:encore_sheets/features/reader/practice/practice_tool_strip.dart';
import 'package:encore_sheets/features/reader/practice/practice_tools.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../helpers/localized_app.dart';
import '../../../helpers/phone_fit.dart';

void main() {
  Future<PracticeTools> pump(
    WidgetTester tester,
    Size size, {
    double scale = 1,
    Locale locale = const Locale('en'),
  }) async {
    await loadAppFonts(tester);
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = scale;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final tools = PracticeTools();
    addTearDown(tools.dispose);
    await tester.pumpWidget(
      LocalizedApp(
        locale: locale,
        home: Scaffold(
          body: Stack(
            children: [
              Positioned(
                top: 100,
                right: 12,
                bottom: 12,
                child: Align(
                  alignment: Alignment.topRight,
                  child: PracticePopover(
                    tools: tools,
                    notes: NotesPanel(
                      marks: ScoreMarks.empty(1),
                      page: 0,
                      lastPage: 0,
                      top: 100,
                      onShowPage: (_) {},
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    return tools;
  }

  for (final size in uprightPhones) {
    testWidgets('upright, the tools are along the top: $size', (tester) async {
      final tools = await pump(tester, size);
      tools.select(PracticeTool.audio);
      await tester.pump();
      final popover = tester.getRect(find.byType(PracticePopover));
      final panel = tester.getRect(find.byType(AudioPanel));
      expect(panel.width, greaterThan(popover.width - 30));
      final buttons = find.byType(PracticeToolButton);
      expect(buttons, findsNWidgets(PracticeTool.values.length));
      final top = tester.getTopLeft(buttons.first).dy;
      for (var i = 1; i < PracticeTool.values.length; i++) {
        expect(tester.getTopLeft(buttons.at(i)).dy, top);
      }
      for (final label in ['Speed', 'Pitch']) {
        expect(isCut(tester, find.text(label)), isFalse, reason: label);
      }
      tools.select(PracticeTool.notes);
      await tester.pump();
      for (final label in ['This page', 'Whole score']) {
        expect(isCut(tester, find.text(label).first), isFalse, reason: label);
      }
      // The pin is still there, and each tool says its name.
      expect(find.byTooltip('Keep on the page'), findsOneWidget);
      await tester.tap(find.byTooltip('Metronome'));
      await tester.pump();
      expect(tools.selected, PracticeTool.metronome);
      expect(tester.takeException(), isNull);
    });

    testWidgets('every tool fits with large text, in German: $size', (
      tester,
    ) async {
      final tools = await pump(
        tester,
        size,
        scale: 1.3,
        locale: const Locale('de'),
      );
      for (final tool in PracticeTool.values) {
        tools.select(tool);
        await tester.pump();
        expect(tester.takeException(), isNull, reason: '$tool');
        expect(
          tester.getRect(find.byType(PracticePopover)).bottom,
          lessThanOrEqualTo(size.height - 12),
        );
      }
    });
  }

  testWidgets('a tablet and a phone sideways keep the rail', (tester) async {
    for (final size in const [Size(640, 320), Size(800, 1280)]) {
      await pump(tester, size);
      expect(find.byType(PracticeToolStrip), findsNothing);
      final buttons = find.byType(PracticeToolButton);
      final (a, b) = (
        tester.getTopLeft(buttons.at(0)),
        tester.getTopLeft(buttons.at(1)),
      );
      expect(a.dx, b.dx);
      expect(a.dy, lessThan(b.dy));
      expect(find.text('METRONOME'), findsOneWidget);
      expect(find.byType(MetronomePanel), findsOneWidget);
    }
  });

  testWidgets('the open tool keeps its state when the phone turns', (
    tester,
  ) async {
    final tools = await pump(tester, uprightPhones.last);
    tools.select(PracticeTool.audio);
    await tester.pump();
    final before = tester.state(find.byType(AudioPanel));
    tester.view.physicalSize = sidewaysPhones.last;
    await tester.pump();
    expect(tester.state(find.byType(AudioPanel)), before);
  });
}
