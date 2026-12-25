import 'package:encore_sheets/features/reader/practice/instrument_key.dart';
import 'package:encore_sheets/features/reader/practice/practice_tools.dart';
import 'package:encore_sheets/features/reader/settings/prefs_store.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  tearDown(() => instrumentKey.value = 0);

  PracticeTools tools({String key = ''}) {
    final t = PracticeTools(key: key);
    addTearDown(t.dispose);
    return t;
  }

  test('the tuner names the written note for the instrument', () {
    final t = tools();
    expect((t.heardNote, t.heardSounding), ('–', null));
    // In C nothing changes: the sounding note's name alone.
    t.heardMidi = 60;
    expect((t.heardNote, t.heardSounding), ('C', null));

    for (final (key, name, sounding, written) in [
      (10, 'B♭', 60, 'D4'),
      (3, 'E♭', 60, 'A4'),
      (5, 'F', 60, 'G4'),
      (9, 'A', 60, 'E♭4'),
      // Across an octave.
      (10, 'B♭', 58, 'C4'),
      (10, 'B♭', 59, 'C♯4'),
      (10, 'B♭', 71, 'C♯5'),
      (3, 'E♭', 63, 'C5'),
      (5, 'F', 65, 'C5'),
      (5, 'F', 64, 'B4'),
      (11, 'B', 59, 'C4'),
    ]) {
      instrumentKey.value = key;
      t.heardMidi = sounding;
      expect(instrumentKey.name, name);
      expect(t.heardNote, written, reason: '$sounding in $name');
    }
    instrumentKey.value = 10;
    t.heardMidi = 59;
    expect(t.heardSounding, 'B3');
  });

  test('a written tone plays what the instrument sounds', () {
    final t = tools()..setToneNote(2);
    instrumentKey.value = 10;
    expect((t.toneName, t.toneSounding), ('D4', 'C4'));
    expect(t.toneHz, closeTo(261.63, 0.01));
    // Below C, into the octave under.
    t.setToneNote(0);
    expect((t.toneName, t.toneSounding), ('C4', 'B♭3'));
    expect(t.toneHz, closeTo(233.08, 0.01));
    instrumentKey.value = 5;
    expect((t.toneName, t.toneSounding), ('C4', 'F3'));
    instrumentKey.value = 3;
    expect((t.toneName, t.toneSounding), ('C4', 'E♭3'));
    instrumentKey.value = 0;
    expect((t.toneName, t.toneSounding), ('C4', null));
  });

  test('the fifth is written and sounds a fifth above its note', () {
    final t = tools()..toggleToneFifth();
    expect(t.toneSounding, isNull);
    instrumentKey.value = 10;
    expect((t.toneNames.join(' '), t.toneSounding), ('A4 E5', 'G4 + D5'));
    // C♯ and its G♯ sound as B and F♯.
    t.setToneNote(1);
    expect((t.toneNames.join(' '), t.toneSounding), ('C♯4 G♯4', 'B3 + F♯4'));
  });

  test('the tone starts on the tonic as the part writes it', () {
    instrumentKey.value = 10;
    final t = tools(key: 'D major');
    expect((t.toneName, t.toneSounding), ('D4', 'C4'));
  });

  test('stepping goes round the twelve keys, telling the open tools', () {
    final t = tools();
    var changes = 0;
    t.addListener(() => changes++);
    instrumentKey.step(-1);
    expect(instrumentKey.name, 'B');
    instrumentKey.step(1);
    expect(instrumentKey.name, 'C');
    expect(changes, 2);
  });

  test('it is saved with the preferences, not the score', () {
    final t = tools();
    final before = t.tunerJson();
    instrumentKey.value = 3;
    expect(t.tunerJson(), before);
    final saved = PrefsStore.toJson()['instrumentKey'];
    instrumentKey
      ..value = 0
      ..restore(saved);
    expect(instrumentKey.name, 'E♭');
    // Preferences from before it, or a bad value: C.
    instrumentKey.restore(null);
    expect(instrumentKey.value, 0);
    instrumentKey.restore(12);
    expect(instrumentKey.value, 0);
  });
}
