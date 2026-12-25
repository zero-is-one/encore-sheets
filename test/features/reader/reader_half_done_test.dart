import 'package:encore_sheets/core/sample_data/sample_library.dart';
import 'package:encore_sheets/core/unsaved_work.dart';
import 'package:encore_sheets/features/ensemble/ensemble_session.dart';
import 'package:encore_sheets/features/midi/midi_hub.dart';
import 'package:encore_sheets/features/reader/browse/batch_edit_panel.dart';
import 'package:encore_sheets/features/reader/reader_screen.dart';
import 'package:encore_sheets/features/reader/widgets/reader_top_bar.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'reader_turns_helpers.dart';

/// Something half done over the page isn't lost without a question,
/// whatever would take it away.
void main() {
  setUp(() {
    Library.shared = Library.sample();
    MidiHub.shared = MidiHub();
  });

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.tap(finder);
    await settleReader(tester);
  }

  int openScore(WidgetTester tester) =>
      tester.widget<ReaderScreen>(find.byType(ReaderScreen).last).score.id;

  /// The leader goes to [s].
  void leaderOn(Score s) {
    final st = (title: s.title, uid: s.uid, page: 0);
    final e = Ensemble.shared;
    e
      ..update(
        () => e
          ..role = EnsembleRole.follow
          ..state = st,
      )
      ..onLeaderMoved!(st);
    addTearDown(
      () => e
        ..role = EnsembleRole.none
        ..state = null,
    );
  }

  group('edits to several scores', () {
    final panel = find.byType(BatchEditPanel);

    Future<void> edit(WidgetTester tester) async {
      final score = sampleScores.first;
      openPdf(score, FakePdf(4));
      await pumpReader(tester, [score]);
      await tap(
        tester,
        find.descendant(
          of: find.byType(ReaderTopBar),
          matching: find.text('Scores'),
        ),
      );
      await tap(tester, find.byTooltip('Select'));
      await tap(tester, find.text('Select all'));
      await tap(tester, find.text('Edit details'));
      final grade = find.descendant(of: panel, matching: find.text('Grade 3'));
      await tester.ensureVisible(grade);
      await settleReader(tester);
      await tap(tester, grade);
    }

    final question = find.text('Discard changes?');

    testWidgets('Escape and a tap on the page ask, and Discard closes', (
      tester,
    ) async {
      await edit(tester);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await settleReader(tester);
      expect(question, findsOneWidget);
      await tap(tester, find.text('Keep editing'));
      expect(panel, findsOneWidget);

      await tester.tapAt(const Offset(1150, 700));
      await settleReader(tester);
      expect(question, findsOneWidget);
      await tap(tester, find.text('Discard'));
      expect(panel, findsNothing);
      expect(UnsavedWork.mayGo(), isNull);
      await closeReader(tester);
    });

    testWidgets('a pedal turns the page behind them', (tester) async {
      await edit(tester);
      await tester.sendKeyEvent(LogicalKeyboardKey.pageDown);
      await settleReader(tester);
      expect(readerView(tester).page, isPositive);
      expect(question, findsNothing);
      expect(panel, findsOneWidget);
      await closeReader(tester);
    });

    testWidgets('a leader waits for them, a link or file asks', (tester) async {
      await edit(tester);
      final there = sampleScores[1];
      leaderOn(there);
      await settleReader(tester);
      expect(panel, findsOneWidget);

      final going = UnsavedWork.save();
      expect(going, isNotNull);
      await settleReader(tester);
      expect(question, findsOneWidget);
      await tap(tester, find.text('Keep editing'));
      expect(await going, isFalse);
      expect(panel, findsOneWidget);

      final cancel = find.descendant(of: panel, matching: find.text('Cancel'));
      await tester.ensureVisible(cancel);
      await settleReader(tester);
      await tap(tester, cancel);
      await settleReader(tester);
      expect(openScore(tester), there.id);
      await closeReader(tester);
    });
  });
}
