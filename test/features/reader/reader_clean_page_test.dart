import 'package:encore_sheets/core/sample_data/sample_library.dart';
import 'package:encore_sheets/features/present/presenter.dart';
import 'package:encore_sheets/features/reader/annotation/annotation_canvas.dart';
import 'package:encore_sheets/features/reader/annotation/annotation_toolbar.dart';
import 'package:encore_sheets/features/reader/annotation/ink/ink_model.dart';
import 'package:encore_sheets/features/reader/annotation/ink/ink_painter.dart';
import 'package:encore_sheets/features/reader/annotation/printed_paste.dart';
import 'package:encore_sheets/features/reader/marks/page_marks_layer.dart';
import 'package:encore_sheets/features/reader/marks/score_marks.dart';
import 'package:encore_sheets/features/reader/settings/app_prefs.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'reader_turns_helpers.dart';

void main() {
  setUp(() {
    Library.shared = Library.sample();
    ScoreInk.clearCache();
    ScoreMarks.clearCache();
  });

  testWidgets('a mirrored clean page hides links and buttons too, and can’t '
      'be marked up', (tester) async {
    final present = Presenter.shared;
    addTearDown(() {
      present
        ..stop()
        ..setClean(true);
    });
    final prefs = InputBindings.shared
      ..bind(ReaderAction.markup, LogicalKeyboardKey.keyM);
    addTearDown(
      () => prefs.unbind(ReaderAction.markup, LogicalKeyboardKey.keyM),
    );
    final score = sampleScores.first;
    openPdf(score, FakePdf(4));
    await pumpReader(tester, [score]);
    expect(find.byType(PageMarksLayer), findsWidgets);
    await tester.tap(find.byTooltip('Annotate').first);
    await settleReader(tester);
    expect(find.byType(AnnotationToolbarLayer), findsOneWidget);

    // Presenting starts while marking up.
    present.clean = true;
    await present.start(mirroredScreen);
    await settleReader(tester);
    expect(find.byType(AnnotationCanvas), findsNothing);
    expect(find.byType(InkLayer), findsNothing);
    expect(find.byType(PageMarksLayer), findsNothing);

    // Marking up is refused, and says why.
    await tester.sendKeyEvent(LogicalKeyboardKey.keyM);
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.textContaining('Clean page hides'), findsOneWidget);
    expect(find.byType(AnnotationCanvas), findsNothing);

    // Mirror shows them, and lets them be edited.
    present.setClean(false);
    await settleReader(tester);
    expect(find.byType(PageMarksLayer), findsWidgets);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyM);
    await settleReader(tester);
    expect(find.byType(AnnotationCanvas), findsWidgets);
    await closeReader(tester);
  });

  testWidgets('the Undo button takes back pasted music with no ink drawn', (
    tester,
  ) async {
    final score = sampleScores.first;
    openPdf(score, FakePdf(4));
    await pumpReader(tester, [score]);
    await tester.tap(find.byTooltip('Annotate').first);
    await settleReader(tester);
    final marks = ScoreMarks.of(score.id);
    pasteWithUndo(
      ScoreInk.of(score.id),
      marks,
      PastedMusic(
        from: 0,
        rect: const Rect.fromLTWH(0.1, 0.2, 0.5, 0.1),
        page: 0,
        at: const Offset(0.2, 0.5),
      ),
    );
    await settleReader(tester);
    await tester.tap(find.byTooltip('Undo'));
    await settleReader(tester);
    expect(marks.pastes, isEmpty);
    await tester.tap(find.byTooltip('Redo'));
    await settleReader(tester);
    expect(marks.pastes, hasLength(1));
    await closeReader(tester);
  });
}
