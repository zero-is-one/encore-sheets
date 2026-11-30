import 'package:encore_sheets/core/midi/midi_message.dart';
import 'package:encore_sheets/features/midi/midi_hub.dart';
import 'package:encore_sheets/features/reader/score_details/details_midi.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../../../helpers/localized_app.dart';
import '../../midi/fake_midi_backend.dart';

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  late FakeMidiBackend fake;

  Future<void> pump(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1200, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    fake = FakeMidiBackend();
    MidiHub.shared = MidiHub(() => fake);
    await tester.runAsync(MidiHub.shared.start);
    await tester.pumpWidget(
      const LocalizedApp(
        home: Scaffold(
          body: SingleChildScrollView(child: DetailsMidi(scoreId: 1)),
        ),
      ),
    );
  }

  testWidgets('messages are added, replaced by presets, and kept', (
    tester,
  ) async {
    await pump(tester);
    expect(find.text('Nothing yet'), findsOneWidget);
    expect(find.textContaining('No MIDI device connected'), findsOneWidget);
    await tester.tap(find.text('Add message'));
    await tester.pump();
    await tester.tap(find.text('Control change'));
    await tester.pump();
    expect(find.text('Control change · ch 1 · CC 7 = 100'), findsOneWidget);
    expect(find.text('B0 07 64'), findsOneWidget);

    await tester.tap(find.text('Strings'));
    await tester.pump();
    expect(find.text('Program change · ch 1 · 48'), findsOneWidget);
    expect(find.text('Control change · ch 1 · CC 7 = 100'), findsNothing);
    expect(MidiHub.shared.of(1).messages, [
      const MidiMessage(MidiKind.programChange, value: 48),
    ]);
  });

  testWidgets('learn waits for a press on a device, then keeps it', (
    tester,
  ) async {
    await pump(tester);
    expect(find.text('Not set'), findsOneWidget);
    await tester.tap(find.text('Learn'));
    await tester.pump();
    expect(find.text('Waiting for a MIDI message…'), findsOneWidget);
    fake.press([0xC0, 12]);
    await tester.pump();
    await tester.pump();
    expect(find.text('Program 12 · ch 1'), findsOneWidget);
    expect(find.text('C0 0C'), findsOneWidget);
    expect(MidiHub.shared.of(1).trigger?.hex, 'C0 0C');
  });

  testWidgets('output lists connected devices', (tester) async {
    await pump(tester);
    await tester.runAsync(
      () => MidiHub.shared.connect(MidiHub.shared.devices.first),
    );
    await tester.pump();
    await tester.tap(find.text('FP-30X'));
    await tester.pump();
    expect(MidiHub.shared.of(1).output, 'FP-30X');
  });
}
