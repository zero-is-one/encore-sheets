import 'package:encore_sheets/core/l10n/l10n.dart';
import 'package:encore_sheets/core/library/library.dart';
import 'package:encore_sheets/core/midi/midi_message.dart';
import 'package:encore_sheets/features/midi/midi_hub.dart';
import 'package:encore_sheets/features/reader/settings/app_prefs.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'fake_midi_backend.dart';

final _en = lookupAppLocalizations(const Locale('en'));

void main() {
  late FakeMidiBackend fake;
  late MidiHub hub;

  setUp(() async {
    fake = FakeMidiBackend();
    hub = MidiHub(() => fake);
    await hub.start();
  });

  tearDown(
    () => Restrictions.shared.update(() {
      Restrictions.shared.passcode = null;
      Restrictions.shared.locked.clear();
    }),
  );

  test('connecting remembers the device; start reconnects it', () async {
    await hub.connect(hub.devices.first);
    expect(hub.connected.map((d) => d.name), ['FP-30X']);
    expect(hub.remembered, {'FP-30X'});

    final again = FakeMidiBackend();
    final next = MidiHub(() => again)..applyJson(hub.toJson());
    await next.start();
    expect(next.connected.map((d) => d.name), ['FP-30X']);

    await next.disconnect(next.connected.first);
    expect(next.connected, isEmpty);
    expect(next.remembered, isEmpty);
  });

  group('a remembered device that comes back', () {
    const pedal = (id: 'u9', name: 'Pedal', connected: false, bluetooth: false);
    late FakeMidiBackend back;
    late MidiHub next;

    setUp(() async {
      back = FakeMidiBackend([pedal]);
      next = MidiHub(() => back);
      await next.start();
      await next.connect(next.devices.single);
      back.asked.clear();
    });

    test('is connected again', () async {
      for (var i = 0; i < 2; i++) {
        back.nowHere([]);
        await pumpEventQueue();
        expect(next.connected, isEmpty);
        back.nowHere([pedal]);
        await pumpEventQueue();
        expect(next.connected.map((d) => d.name), ['Pedal']);
      }
      // Dropped, but never off the list.
      back.nowHere([pedal]);
      await pumpEventQueue();
      expect(next.connected, hasLength(1));
      expect(back.asked, ['u9', 'u9', 'u9']);
    });

    test('is tried once each time when it refuses', () async {
      back
        ..refuses = true
        ..nowHere([]);
      await pumpEventQueue();
      back.nowHere([pedal]);
      await pumpEventQueue();
      expect(back.asked, ['u9']);
      expect(next.connected, isEmpty);
    });

    test('stays off once disconnected by hand', () async {
      await next.disconnect(next.connected.single);
      back.nowHere([]);
      await pumpEventQueue();
      back.nowHere([pedal]);
      await pumpEventQueue();
      expect(back.asked, isEmpty);
    });
  });

  test('learn takes the next press, not releases or clock', () async {
    final learned = hub.learn();
    expect(hub.learning, isTrue);
    fake
      ..press([0xF8])
      ..press([0x80, 60, 0])
      ..press([0xB0, 64, 0])
      ..press([0xB0, 64, 127]);
    final m = await learned;
    expect(m?.triggerLabel(_en), 'CC 64 · ch 1');
    expect(hub.learning, isFalse);
  });

  test('bound presses run actions; one message, one action', () async {
    final got = <ReaderAction>[];
    hub.actions.listen(got.add);
    final pedal = MidiMessage.fromBytes([0xB0, 64, 127]);
    hub
      ..bind(ReaderAction.previous, pedal)
      ..bind(ReaderAction.next, pedal);
    expect(hub.bindings[ReaderAction.previous], isEmpty);
    fake
      ..press([0xB0, 64, 100]) // any non-zero value
      ..press([0xB0, 64, 0]); // the release does nothing
    await pumpEventQueue();
    expect(got, [ReaderAction.next]);
  });

  group('a pedal that sends a run of values', () {
    final got = <ReaderAction>[];
    const sweep = [0, 20, 45, 70, 100, 127, 90, 60, 30, 0];

    void send(List<int> values, {String from = 'u1', int status = 0xB0}) {
      for (final v in values) {
        fake.press([status, 64, v], from: from);
      }
    }

    setUp(() {
      got.clear();
      hub
        ..actions.listen(got.add)
        ..bind(ReaderAction.next, MidiMessage.fromBytes([0xB0, 64, 127]));
    });

    test('runs its action once each time it goes down', () async {
      send(sweep);
      await pumpEventQueue();
      expect(got, hasLength(1));
      send(sweep);
      await pumpEventQueue();
      expect(got, hasLength(2));
    });

    test('switches and pedals with no release work as before', () async {
      send([127, 0, 127, 0]);
      await pumpEventQueue();
      expect(got, hasLength(2));
      send([127, 127, 127]);
      await pumpEventQueue();
      expect(got, hasLength(5));
    });

    test('keeps devices and channels apart', () async {
      hub.bind(ReaderAction.previous, MidiMessage.fromBytes([0xB1, 64, 127]));
      send([60]);
      send([80], from: 'b1');
      send([90], status: 0xB1);
      await pumpEventQueue();
      expect(got, [
        ReaderAction.next,
        ReaderAction.next,
        ReaderAction.previous,
      ]);
    });

    test('starts over when the device disconnects', () async {
      await hub.connect(hub.devices.first);
      send([60]);
      // Refreshed with the device still there: the same press.
      await hub.refresh();
      send([90]);
      await pumpEventQueue();
      expect(got, hasLength(1));
      // Out of reach mid-press, then back.
      fake.disconnect('u1');
      await hub.refresh();
      send([70]);
      await pumpEventQueue();
      expect(got, hasLength(2));
    });

    test('opens a score once', () async {
      final opened = <int>[];
      hub
        ..scoreRequests.listen(opened.add)
        ..of(7).trigger = MidiMessage.fromBytes([0xB0, 64, 1]);
      send(sweep);
      await pumpEventQueue();
      expect(opened, [7]);
      expect(got, isEmpty);
    });

    test("the rest of the press Learn takes doesn't run anything", () async {
      final learned = hub.learn();
      send([20]);
      hub.bind(ReaderAction.markup, (await learned)!);
      send([45, 70, 100, 127, 60, 0]);
      await pumpEventQueue();
      expect(got, isEmpty);
      send([30]);
      await pumpEventQueue();
      expect(got, [ReaderAction.markup]);
    });
  });

  test(
    'locked by Restrictions: pedals work; setup, automation are off',
    () async {
      final got = <ReaderAction>[];
      final opened = <int>[];
      hub.actions.listen(got.add);
      hub.scoreRequests.listen(opened.add);
      await hub.connect(hub.devices.first);
      final pedal = MidiMessage.fromBytes([0xB0, 64, 127]);
      final note = MidiMessage.fromBytes([0x90, 60, 100]);
      hub
        ..bind(ReaderAction.next, pedal)
        ..bind(ReaderAction.previous, note)
        ..of(7).trigger = note
        ..of(7).messages.add(MidiMessage.preset(MidiKind.programChange));
      Restrictions.shared.update(() {
        Restrictions.shared.passcode = '1234';
        Restrictions.shared.locked.add(Restriction.connections);
      });
      expect(hub.locked, isTrue);

      // A bound pedal still turns the page.
      fake.press([0xB0, 64, 127]);
      // The trigger doesn't open its score: the note runs its action.
      fake.press([0x90, 60, 100]);
      await pumpEventQueue();
      expect(got, [ReaderAction.next, ReaderAction.previous]);
      expect(opened, isEmpty);

      // Nothing is sent out.
      expect(hub.scoreOpened(7), 0);
      expect(hub.sendAll([pedal]), 0);
      expect(fake.sent, isEmpty);

      // Learn gives nothing; bindings don't change.
      expect(await hub.learn(), isNull);
      expect(hub.learning, isFalse);
      hub
        ..unbind(ReaderAction.next, pedal)
        ..bind(ReaderAction.markup, pedal);
      expect(hub.bindings[ReaderAction.next], [pedal]);
      expect(hub.bindings[ReaderAction.markup], isEmpty);
    },
  );

  test('locking while Learn waits: the press is ignored', () async {
    final learned = hub.learn();
    Restrictions.shared.update(() {
      Restrictions.shared.passcode = '1234';
      Restrictions.shared.locked.add(Restriction.connections);
    });
    fake.press([0xB0, 64, 127]);
    expect(await learned, isNull);
  });

  test('a score trigger opens the score before any action', () async {
    final opened = <int>[];
    final got = <ReaderAction>[];
    hub.scoreRequests.listen(opened.add);
    hub.actions.listen(got.add);
    final note = MidiMessage.fromBytes([0x90, 60, 100]);
    hub
      ..bind(ReaderAction.next, note)
      ..of(7).trigger = note;
    fake.press([0x90, 60, 30]);
    await pumpEventQueue();
    expect(opened, [7]);
    expect(got, isEmpty);
  });

  test('opening a score sends its messages to the chosen devices', () async {
    for (final d in [...hub.devices]) {
      await hub.connect(d);
    }
    final s = hub.of(3)
      ..messages.add(MidiMessage.preset(MidiKind.programChange));
    expect(hub.scoreOpened(3), 2);
    expect(fake.sent.map((e) => '${e.$1} ${e.$2}'), [
      '[192, 5] u1',
      '[192, 5] b1',
    ]);
    fake.sent.clear();
    s.output = 'BlueBoard';
    expect(hub.scoreOpened(3), 1);
    expect(fake.sent.single.$2, 'b1');
    expect(hub.scoreOpened(99), 0);
  });

  test("a score in the Trash doesn't take its trigger's messages", () {
    Library.shared = Library.sample();
    final id = Library.shared.scores.first.id;
    final m = MidiMessage.fromBytes([0x90, 61, 1]);
    hub
      ..of(id).trigger = m
      ..bind(ReaderAction.markup, m);
    expect(hub.scoreFor(m), id);
    Library.shared.trashScores([id]);
    expect(hub.scoreFor(m), isNull);
    Library.shared.recover(id);
    expect(hub.scoreFor(m), id);
  });

  test('saves bindings and score MIDI', () {
    hub
      ..bind(ReaderAction.markup, MidiMessage.fromBytes([0xC0, 9]))
      ..of(4).output = 'FP-30X'
      ..of(4).trigger = MidiMessage.fromBytes([0x90, 61, 1])
      ..of(4).messages.add(MidiMessage.preset(MidiKind.bankProgram));
    final copy = MidiHub(() => fake)..applyJson(hub.toJson());
    expect(copy.bindings[ReaderAction.markup]!.single.hex, 'C0 09');
    final s = copy.scores[4]!;
    expect(s.output, 'FP-30X');
    expect(s.trigger?.hex, '90 3D 01');
    expect(s.messages.single.kind, MidiKind.bankProgram);
  });

  test('a scan with Bluetooth off says so', () async {
    fake.bluetoothOn = false;
    await hub.scan();
    expect(hub.scanning, isFalse);
    expect(hub.error?.problem, MidiProblem.bluetoothOff);
    expect(hub.error?.message(_en), contains('Bluetooth'));
    fake.bluetoothOn = true;
    await hub.scan();
    expect(hub.scanning, isTrue);
    await hub.scan();
    expect(fake.scanning, isFalse);
  });

  test('no Bluetooth MIDI here: scan does nothing', () async {
    expect(hub.bluetoothSupported, isTrue);
    fake.bluetoothSupported = false;
    expect(hub.bluetoothSupported, isFalse);
    await hub.scan();
    expect(hub.scanning, isFalse);
    expect(hub.error, isNull);
    // Not started: MIDI isn't available yet.
    expect(MidiHub(() => fake).bluetoothSupported, isFalse);
  });
}
