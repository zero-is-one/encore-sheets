import 'package:encore_sheets/core/midi/midi_message.dart';
import 'package:encore_sheets/features/midi/midi_hub.dart';
import 'package:encore_sheets/features/reader/settings/app_prefs.dart';
import 'package:encore_sheets/features/reader/settings/pages/midi_page.dart';
import 'package:encore_sheets/features/reader/settings/reader_action_groups.dart';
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
    // Nothing connected: no actions to learn, a note to connect one.
    expect(find.text('Learn…'), findsNothing);
    expect(find.textContaining('Connect a device above'), findsOneWidget);

    await tester.tap(find.text('Connect').first);
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pump();
    expect(find.text('Connected'), findsOneWidget);
    expect(find.text('Disconnect'), findsOneWidget);
    // The grouped actions wait under their group's line.
    final ungrouped = ReaderAction.values.where((a) => a.group == null);
    expect(find.text('Learn…'), findsNWidgets(ungrouped.length));
    await tester.tap(find.text('Tabs'));
    await tester.pump();
    expect(find.text('Next tab'), findsOneWidget);
    expect(find.text('Learn…'), findsNWidgets(ungrouped.length + 4));
    await tester.tap(find.text('Tabs'));
    await tester.pump();
    expect(find.text('Learn…'), findsNWidgets(ungrouped.length));
    expect(find.textContaining('Connect a device above'), findsNothing);

    await tester.tap(find.text('Learn…').first);
    await tester.pump();
    expect(find.text('Press on the device…'), findsOneWidget);
    fake.press([0xB0, 64, 127]);
    await tester.pump();
    await tester.pump();
    expect(find.text('CC 64 · ch 1'), findsOneWidget);
    expect(MidiHub.shared.bindings[ReaderAction.next]!.single.hex, 'B0 40 7F');

    await tester.tap(find.text('CC 64 · ch 1'));
    await tester.pump();
    expect(MidiHub.shared.bindings[ReaderAction.next], isEmpty);

    // The toast's Undo binds it again.
    await tester.tap(find.text('Undo'));
    await tester.pump();
    expect(find.text('CC 64 · ch 1'), findsOneWidget);
    expect(MidiHub.shared.bindings[ReaderAction.next]!.single.hex, 'B0 40 7F');
    await tester.pump(const Duration(seconds: 8));
  });

  testWidgets('no Bluetooth MIDI: no Scan row, no Bluetooth in the note', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final fake = FakeMidiBackend()..bluetoothSupported = false;
    MidiHub.shared = MidiHub(() => fake);
    await tester.runAsync(MidiHub.shared.start);
    await tester.pumpWidget(
      const LocalizedApp(
        home: Scaffold(body: SingleChildScrollView(child: MidiPage())),
      ),
    );
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pump();
    expect(find.text('Scan'), findsNothing);
    expect(find.textContaining('USB devices appear'), findsOneWidget);
    expect(find.textContaining('pairing mode'), findsNothing);
  });

  testWidgets('locked by Restrictions: a note, no Learn, no removing', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    addTearDown(
      () => Restrictions.shared.update(() {
        Restrictions.shared.passcode = null;
        Restrictions.shared.locked.clear();
      }),
    );
    final fake = FakeMidiBackend();
    final hub = MidiHub.shared = MidiHub(() => fake);
    await tester.runAsync(hub.start);
    await tester.runAsync(() => hub.connect(hub.devices.first));
    hub.bind(ReaderAction.next, MidiMessage.fromBytes([0xB0, 64, 127]));
    Restrictions.shared.update(() {
      Restrictions.shared.passcode = '1234';
      Restrictions.shared.locked.add(Restriction.connections);
    });
    await tester.pumpWidget(
      const LocalizedApp(
        home: Scaffold(body: SingleChildScrollView(child: MidiPage())),
      ),
    );
    await tester.pump();
    expect(find.textContaining('Locked by Restrictions'), findsOneWidget);
    expect(find.text('Learn…'), findsNothing);
    expect(find.textContaining('Connect a device above'), findsNothing);
    await tester.tap(find.text('CC 64 · ch 1'));
    await tester.pump();
    expect(hub.bindings[ReaderAction.next], hasLength(1));

    // The passcode opens the setup, not the automation.
    await tester.tap(find.text('Enter passcode'));
    await tester.pumpAndSettle();
    expect(find.text('Passcode to open MIDI setup'), findsOneWidget);
    for (final d in ['1', '2', '3', '4']) {
      await tester.tap(find.text(d));
      await tester.pump();
    }
    await tester.pumpAndSettle();
    addTearDown(Restrictions.shared.closeAll);
    expect(hub.locked, isFalse);
    expect(hub.sendAll([MidiMessage.preset(MidiKind.programChange)]), 0);
    expect(find.textContaining('Locked by Restrictions'), findsNothing);
    expect(find.text('Learn…'), findsWidgets);
  });
}
