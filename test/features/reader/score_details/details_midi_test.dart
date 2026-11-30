import 'package:encore_sheets/features/reader/score_details/details_midi.dart';
import 'package:encore_sheets/features/reader/score_details/midi_message.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  Future<void> pump(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1200, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: SingleChildScrollView(child: DetailsMidi())),
      ),
    );
  }

  test('messages read as a label and hex', () {
    final pc = MidiMessage.preset(MidiKind.programChange);
    expect(pc.label, 'Program change · ch 1 · 5');
    expect(pc.hex, 'C0 05');
    expect(MidiMessage.preset(MidiKind.noteOn).label, 'Note on · ch 1 · C4');
    expect(MidiMessage.preset(MidiKind.bankProgram).hex, 'B0 00 00 C0 05');
  });

  testWidgets('add a message from a preset; saved presets replace them', (
    tester,
  ) async {
    await pump(tester);
    expect(find.text('Program change · ch 1 · 5'), findsOneWidget);
    await tester.tap(find.text('Add message'));
    await tester.pump();
    await tester.tap(find.text('Control change'));
    await tester.pump();
    expect(find.text('Control change · ch 1 · CC 7 = 100'), findsOneWidget);
    expect(find.text('B0 07 64'), findsOneWidget);
    expect(find.text('Add message'), findsOneWidget);

    await tester.tap(find.text('Strings'));
    await tester.pump();
    expect(find.text('Program change · ch 1 · 48'), findsOneWidget);
    expect(find.text('Control change · ch 1 · CC 7 = 100'), findsNothing);
  });

  testWidgets('learn waits for a message, then fills it in', (tester) async {
    await pump(tester);
    expect(find.text('Not set'), findsOneWidget);
    await tester.tap(find.text('Learn'));
    await tester.pump();
    expect(find.text('Waiting for a MIDI message…'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 1600));
    expect(find.text('Program change · ch 1 · 12'), findsOneWidget);
    expect(find.text('C0 0C'), findsOneWidget);
  });
}
