import 'package:encore_sheets/core/midi/midi_message.dart';
import 'package:encore_sheets/features/midi/midi_hub.dart';
import 'package:encore_sheets/features/reader/reader_shortcuts.dart';
import 'package:encore_sheets/features/reader/settings/app_prefs.dart';
import 'package:encore_sheets/features/reader/settings/double_press.dart';
import 'package:encore_sheets/features/reader/settings/prefs_store.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../midi/fake_midi_backend.dart';

Duration _ms(int ms) => Duration(milliseconds: ms);

void main() {
  tearDown(() => DoublePress.shared.milliseconds = 0);

  test('off, every press runs', () {
    final d = DoublePress();
    expect(d.tooSoon(ReaderAction.next, _ms(1000)), isNull);
    expect(d.tooSoon(ReaderAction.next, _ms(1010)), isNull);
  });

  test('ignores the same action from the press that ran, not others', () {
    final d = DoublePress()..milliseconds = 200;
    expect(d.tooSoon(ReaderAction.next, _ms(1000)), isNull);
    expect(d.tooSoon(ReaderAction.next, _ms(1080)), _ms(80));
    // A quick Previous after a wrong Next.
    expect(d.tooSoon(ReaderAction.previous, _ms(1090)), isNull);
    // Ignored presses don't start the time again.
    expect(d.tooSoon(ReaderAction.next, _ms(1150)), _ms(150));
    expect(d.tooSoon(ReaderAction.next, _ms(1200)), isNull);
  });

  test('cycles through its times and is saved', () {
    final d = DoublePress.shared;
    final seen = [for (var i = 0; i < 4; i++) (d..cycle()).milliseconds];
    expect(seen, [200, 300, 500, 0]);
    d.milliseconds = 300;
    expect(PrefsStore.toJson()['ignoreDoublePresses'], 300);
    d.milliseconds = 123;
    expect(d.milliseconds, 0);
  });

  testWidgets('a bouncing pedal turns one page', (tester) async {
    var now = _ms(1000);
    final d = DoublePress.shared..milliseconds = 200;
    final clock = d.clock;
    d.clock = () => now;
    addTearDown(() => d.clock = clock);
    final ran = <ReaderAction>[];
    await tester.pumpWidget(
      MaterialApp(
        home: ReaderKeys(
          bindings: readerShortcuts(onAction: ran.add, onEscape: () {}),
          child: const Focus(autofocus: true, child: SizedBox()),
        ),
      ),
    );
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.pageDown);
    now += _ms(60);
    await tester.sendKeyEvent(LogicalKeyboardKey.pageDown);
    expect(ran, [ReaderAction.next]);
    now += _ms(60);
    await tester.sendKeyEvent(LogicalKeyboardKey.pageUp);
    now += _ms(200);
    await tester.sendKeyEvent(LogicalKeyboardKey.pageDown);
    expect(ran, [ReaderAction.next, ReaderAction.previous, ReaderAction.next]);
  });

  test('MIDI presses are ignored too; a listener takes them all', () async {
    var now = _ms(1000);
    final d = DoublePress.shared..milliseconds = 200;
    final clock = d.clock;
    d.clock = () => now;
    addTearDown(() => d.clock = clock);
    final fake = FakeMidiBackend();
    final hub = MidiHub(() => fake);
    await hub.start();
    final ran = <ReaderAction>[];
    hub
      ..bind(ReaderAction.next, MidiMessage.fromBytes([0xB0, 64, 127]))
      ..actions.listen(ran.add);
    void tap() => fake
      ..press([0xB0, 64, 127])
      ..press([0xB0, 64, 0]);
    tap();
    now += _ms(80);
    tap();
    now += _ms(200);
    tap();
    await pumpEventQueue();
    expect(ran, hasLength(2));

    final heard = <String?>[];
    hub.onPress = (m, device) => heard.add(device);
    now += _ms(1000);
    tap();
    await pumpEventQueue();
    expect(heard, ['FP-30X']);
    expect(ran, hasLength(2));
  });
}
