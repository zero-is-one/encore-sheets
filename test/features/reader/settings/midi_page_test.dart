import 'package:encore_sheets/features/midi/midi_hub.dart';
import 'package:encore_sheets/features/reader/settings/app_prefs.dart';
import 'package:encore_sheets/features/reader/settings/pages/midi_page.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../../../helpers/localized_app.dart';
import '../../midi/fake_midi_backend.dart';

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  testWidgets('connect a device, then learn a pedal for Next page', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final fake = FakeMidiBackend();
    MidiHub.shared = MidiHub(() => fake);
    await tester.runAsync(MidiHub.shared.start);
    await tester.pumpWidget(
      const LocalizedApp(
        home: Scaffold(body: SingleChildScrollView(child: MidiPage())),
      ),
    );
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pump();
    expect(find.text('FP-30X'), findsOneWidget);
    expect(find.text('BlueBoard'), findsOneWidget);

    await tester.tap(find.text('Connect').first);
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pump();
    expect(find.text('Connected'), findsOneWidget);
    expect(find.text('Disconnect'), findsOneWidget);

    await tester.tap(find.text('Learn…').first);
    await tester.pump();
    expect(find.text('Press on the device…'), findsOneWidget);
    fake.press([0xB0, 64, 127]);
    await tester.pump();
    await tester.pump();
    expect(find.text('CC 64 · ch 1'), findsOneWidget);
    expect(
      MidiHub.shared.bindings[ReaderAction.next]!.single.hex,
      'B0 40 7F',
    );

    await tester.tap(find.text('CC 64 · ch 1'));
    await tester.pump();
    expect(MidiHub.shared.bindings[ReaderAction.next], isEmpty);
  });
}
