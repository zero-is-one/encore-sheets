import 'package:encore_sheets/core/midi/midi_message.dart';
import 'package:encore_sheets/core/sample_data/sample_library.dart';
import 'package:encore_sheets/core/unsaved_work.dart';
import 'package:encore_sheets/features/midi/midi_hub.dart';
import 'package:encore_sheets/features/reader/browse/batch_edit_panel.dart';
import 'package:encore_sheets/features/reader/settings/app_prefs.dart';
import 'package:encore_sheets/features/reader/tabs/reader_tabs.dart';
import 'package:encore_sheets/features/reader/widgets/reader_top_bar.dart';
import 'package:flutter_test/flutter_test.dart';

import 'reader_turns_helpers.dart';

/// Edits to several scores stay when a pedal goes to a setlist piece whose
/// PDF isn't open. Opens a real PDF, so apart from reader_half_done_test.
void main() {
  testWidgets('a pedal goes on in the setlist behind edits to several scores '
      'once its PDF is open', (tester) async {
    Library.shared = Library.sample();
    MidiHub.shared = MidiHub();
    const press = [0xB0, 24, 127];
    MidiHub.shared.bind(ReaderAction.scoreEnd, MidiMessage.fromBytes(press));
    final scores = sampleScores.take(5).toList();
    // A PDF of its own: the samples share one.
    Library.bumpRevision(scores.last.id);
    openPdf(scores.first, FakePdf(4));
    await pumpReader(tester, scores);

    Future<void> tap(Finder finder) async {
      await tester.tap(finder);
      await settleReader(tester);
    }

    final panel = find.byType(BatchEditPanel);
    await tap(
      find.descendant(
        of: find.byType(ReaderTopBar),
        matching: find.text('Scores'),
      ),
    );
    await tap(find.byTooltip('Select'));
    await tap(find.text('Select all'));
    await tap(find.text('Edit details'));
    final grade = find.descendant(of: panel, matching: find.text('Grade 3'));
    await tester.ensureVisible(grade);
    await settleReader(tester);
    await tap(grade);

    int? showing() => ReaderTabs.shared.current?.scoreId;
    MidiHub.shared.receive((bytes: press, device: 'Pedal'));
    await settleReader(tester);
    expect(panel, findsOneWidget);
    expect(showing(), scores.first.id);
    for (var i = 0; i < 100 && showing() != scores.last.id; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await tester.pump();
    }
    expect(showing(), scores.last.id);
    await settleReader(tester);
    expect(panel, findsOneWidget);
    expect(find.text('Discard changes?'), findsNothing);
    expect(UnsavedWork.unfinished.value, isNotEmpty);
    await closeReader(tester);
  });
}
