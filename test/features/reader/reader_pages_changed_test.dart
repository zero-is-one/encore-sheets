import 'package:encore_sheets/core/sample_data/sample_library.dart';
import 'package:encore_sheets/core/widgets/app_toast.dart';
import 'package:encore_sheets/features/pages/page_editor_actions.dart';
import 'package:encore_sheets/features/pages/page_editor_screen.dart';
import 'package:encore_sheets/features/reader/annotation/annotation_toolbar.dart';
import 'package:encore_sheets/features/reader/annotation/ink/ink_model.dart';
import 'package:encore_sheets/features/reader/marks/action_buttons_editor.dart';
import 'package:encore_sheets/features/reader/marks/buttons_editor_layer.dart';
import 'package:encore_sheets/features/reader/marks/score_marks.dart';
import 'package:encore_sheets/features/reader/reader_models.dart';
import 'package:encore_sheets/features/reader/reader_screen.dart';
import 'package:encore_sheets/features/reader/widgets/reader_top_bar.dart';
import 'package:flutter_test/flutter_test.dart';

import 'reader_turns_helpers.dart';

/// The pages of the open score change (Undo after Rearrange, an assistant)
/// around a tool that works on them.
void main() {
  late Score score;

  setUp(() {
    Library.shared = Library.sample();
    ScoreInk.clearCache();
    ScoreMarks.clearCache();
    ReaderPrefs.shared.autoHide = false;
    score = sampleScores.first;
  });
  tearDown(() => ReaderPrefs.shared.autoHide = true);

  Future<void> openTool(WidgetTester tester, String name) async {
    await tester.tap(
      find.descendant(
        of: find.byType(ReaderTopBar),
        matching: find.byTooltip('More'),
      ),
    );
    await settleReader(tester);
    await tester.tap(find.text(name).last);
    await settleReader(tester);
  }

  /// As after Rearrange: its toast with Undo.
  Future<void> rearranged(WidgetTester tester) async {
    showUndoToast(
      tester.element(find.byType(ReaderScreen)),
      'Pages saved',
      () {},
      about: pagesToast(score.id),
    );
    await tester.pump();
    expect(find.text('Pages saved'), findsOneWidget);
  }

  ActionButtonsEditor editor(WidgetTester tester) =>
      tester.widget<ButtonsEditorLayer>(find.byType(ButtonsEditorLayer)).editor;

  testWidgets('opening Buttons takes away the Undo of a page edit', (
    tester,
  ) async {
    openPdf(score, FakePdf(4));
    await pumpReader(tester, [score]);
    await rearranged(tester);
    await openTool(tester, 'Buttons & Links');
    expect(find.byType(ButtonsEditorLayer), findsOneWidget);
    expect(find.text('Pages saved'), findsNothing);
    await closeReader(tester);
  });

  testWidgets('Rearrange offers Recover for a score in the Trash', (
    tester,
  ) async {
    openPdf(score, FakePdf(4));
    await pumpReader(tester, [score]);
    Library.shared.trashScores([score.id]);
    await settleReader(tester);
    await openTool(tester, 'Rearrange');
    expect(find.byType(PageEditorScreen), findsNothing);
    await tester.tap(find.text('Recover'));
    await settleReader(tester);
    expect(Library.shared.isTrashed(score.id), isFalse);
    await closeReader(tester);
  });

  testWidgets('marking up takes away the Undo of a page edit', (tester) async {
    openPdf(score, FakePdf(4));
    await pumpReader(tester, [score]);
    await rearranged(tester);
    await tester.tap(find.byTooltip('Annotate').first);
    await settleReader(tester);
    expect(find.byType(AnnotationToolbarLayer), findsOneWidget);
    expect(find.text('Pages saved'), findsNothing);
    await closeReader(tester);
  });

  testWidgets('Buttons undoes nothing from before the pages changed', (
    tester,
  ) async {
    final marks = ScoreMarks.of(score.id)
      ..links.clear()
      ..buttons.clear();
    openPdf(score, FakePdf(4));
    await pumpReader(tester, [score]);
    await openTool(tester, 'Buttons & Links');
    editor(tester)
      ..placeButton(ButtonAction.tempo, 0, const Offset(0.5, 0.5), label: 'A')
      ..placeButton(ButtonAction.tempo, 2, const Offset(0.5, 0.5), label: 'B');
    await tester.pump();
    expect(editor(tester).canUndo, isTrue);

    // A page goes in front.
    marks.remapPages([null, 0, 1, 2]);
    await tester.pump();
    final now = editor(tester);
    expect(now.canUndo, isFalse);
    now.discard();
    expect([for (final b in marks.buttons) b.page], [1, 3]);
    await closeReader(tester);
  });
}
