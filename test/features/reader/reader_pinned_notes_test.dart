import 'package:encore_sheets/core/sample_data/sample_library.dart';
import 'package:encore_sheets/features/reader/marks/score_marks.dart';
import 'package:encore_sheets/features/reader/practice/pinned_tools.dart';
import 'package:encore_sheets/features/reader/practice/practice_tools.dart';
import 'package:encore_sheets/features/reader/settings/app_prefs.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'reader_turns_helpers.dart';

void main() {
  late Score a;

  setUp(() {
    Library.shared = Library.sample();
    a = sampleScores.first;
  });

  int page(WidgetTester tester) => readerView(tester).page;

  Future<void> next(WidgetTester tester) async {
    await tester.sendKeyEvent(LogicalKeyboardKey.pageDown);
    await settleReader(tester);
  }

  testWidgets('pinned notes follow the page with the controls hidden', (
    tester,
  ) async {
    ScoreMarks.of(a.id).notes
      ..clear()
      ..addAll([
        PracticeNote(text: 'Slow here', page: 0),
        PracticeNote(text: 'Watch the F sharp', page: 1),
      ]);
    addTearDown(ScoreMarks.of(a.id).notes.clear);
    InputBindings.shared.bind(ReaderAction.controls, LogicalKeyboardKey.f8);
    addTearDown(
      () => InputBindings.shared.unbind(
        ReaderAction.controls,
        LogicalKeyboardKey.f8,
      ),
    );
    PinnedTools.shared.toggle(PracticeTool.notes);
    addTearDown(PinnedTools.shared.reset);
    openPdf(a, FakePdf(3));
    await pumpReader(tester, [a], display: (o) => o.twoUp = false);
    await tester.sendKeyEvent(LogicalKeyboardKey.f8);
    await settleReader(tester);
    expect(find.text('Slow here'), findsOneWidget);
    await next(tester);
    expect(page(tester), 1);
    expect(find.text('Slow here'), findsNothing);
    expect(find.text('Watch the F sharp'), findsOneWidget);
    await closeReader(tester);
  });
}
