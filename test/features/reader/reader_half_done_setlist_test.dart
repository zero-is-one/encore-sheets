import 'package:encore_sheets/core/midi/midi_message.dart';
import 'package:encore_sheets/core/sample_data/sample_library.dart';
import 'package:encore_sheets/core/unsaved_work.dart';
import 'package:encore_sheets/features/midi/midi_hub.dart';
import 'package:encore_sheets/features/reader/browse/batch_edit_panel.dart';
import 'package:encore_sheets/features/reader/marks/score_marks.dart';
import 'package:encore_sheets/features/reader/settings/app_prefs.dart';
import 'package:encore_sheets/features/reader/tabs/reader_tabs.dart';
import 'package:encore_sheets/features/reader/widgets/reader_top_bar.dart';
import 'package:flutter_test/flutter_test.dart';

import 'reader_turns_helpers.dart';

/// Edits to several scores stay when a pedal goes to a setlist piece whose
/// PDF isn't open. Opens real PDFs, so apart from reader_half_done_test, and
/// all in one reader.
void main() {
  testWidgets('a pedal goes on in the setlist behind edits to several scores '
      'once its PDF is open', (tester) async {
    Library.shared = Library.sample();
    MidiHub.shared = MidiHub();
    const end = [0xB0, 24, 127];
    const start = [0xB0, 25, 127];
    const button = [0xB0, 26, 127];
    for (final (action, bytes) in [
      (ReaderAction.scoreEnd, end),
      (ReaderAction.scoreStart, start),
      (ReaderAction.nextButton, button),
    ]) {
      MidiHub.shared.bind(action, MidiMessage.fromBytes(bytes));
    }
    void press(List<int> bytes) =>
        MidiHub.shared.receive((bytes: bytes, device: 'Pedal'));
    int? showing() => ReaderTabs.shared.current?.scoreId;

    final scores = sampleScores.take(7).toList();
    final [first, ..., there, _, last] = scores;
    // PDFs of their own: the samples share one.
    Library.bumpRevision(there.id);
    Library.bumpRevision(last.id);
    ScoreMarks.of(first.id).buttons
      ..clear()
      ..add(
        PageButton(
          page: 0,
          at: const Offset(0.5, 0.5),
          label: 'On',
          action: ButtonAction.openScore,
          value: Library.shared.byId(there.id).uid,
        ),
      );
    addTearDown(() => ScoreMarks.forget(first.id));
    openPdf(first, FakePdf(4));
    await pumpReader(tester, scores);

    Future<void> tap(Finder finder) async {
      await tester.tap(finder);
      await settleReader(tester);
    }

    /// Lets PDFs open, until another piece shows.
    Future<void> wait({required int rounds}) async {
      for (var i = 0; i < rounds && showing() == first.id; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 100)),
        );
        await tester.pump();
      }
    }

    final panel = find.byType(BatchEditPanel);
    await tap(
      find.descendant(
        of: find.byType(ReaderTopBar),
        matching: find.byTooltip('Scores'),
      ),
    );
    await tap(find.byTooltip('Select'));
    await tap(find.text('Select all'));
    await tap(find.text('Edit details'));
    final grade = find.descendant(of: panel, matching: find.text('Grade 3'));
    await tester.ensureVisible(grade);
    await settleReader(tester);
    await tap(grade);

    // Told to go back before it's open, the reader stays.
    press(end);
    await tester.pump();
    press(start);
    await wait(rounds: 30);
    expect(showing(), first.id);

    press(button);
    await settleReader(tester);
    expect(panel, findsOneWidget);
    await wait(rounds: 100);
    expect(showing(), there.id);
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byTooltip('Back to ${first.title}'), findsOneWidget);
    await settleReader(tester);
    expect(panel, findsOneWidget);
    expect(find.text('Discard changes?'), findsNothing);
    expect(UnsavedWork.unfinished.value, isNotEmpty);
    await closeReader(tester);
  });
}
