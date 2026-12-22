import 'package:clock/clock.dart';
import 'package:encore_sheets/features/reader/practice/metronome.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('tempo stays between 30 and 240 BPM and is named', () {
    final m = Metronome();
    addTearDown(m.dispose);
    m.setBpm(10);
    expect(m.bpm, Metronome.minBpm);
    m.setBpm(500);
    expect(m.bpm, Metronome.maxBpm);
    m.setBpm(110);
    expect(m.tempoName, 'Moderato');
  });

  test('tap tempo averages the gaps between taps', () {
    final m = Metronome();
    addTearDown(m.dispose);
    final start = DateTime(2026);
    for (var i = 0; i < 4; i++) {
      m.tap(start.add(Duration(milliseconds: 500 * i)));
    }
    expect(m.bpm, 120);
    // A pause of more than 2 s starts a new measurement.
    m
      ..tap(start.add(const Duration(seconds: 10)))
      ..tap(start.add(const Duration(seconds: 11)));
    expect(m.bpm, 60);
  });

  testWidgets('count in clicks lead-in bars, then keeps going', (tester) async {
    var turns = 0;
    final m = Metronome()
      ..onAutoTurn = (() => turns++)
      ..setBpm(120)
      ..setBeatsPerBar(4)
      ..setCountIn(on: true, bars: 2)
      ..setAutoturn(on: true, beats: 4)
      ..toggle();
    addTearDown(m.dispose);
    expect(m.countingIn, isTrue);
    expect((m.countInBar, m.countInLength), (1, 2));
    await tester.pump(const Duration(milliseconds: 500 * 4 + 10));
    expect(m.countInBar, 2);
    await tester.pump(const Duration(milliseconds: 500 * 3));
    expect(m.countingIn, isTrue);
    // Autoturn waits for the music: no turn during the 8 lead-in beats.
    expect(turns, 0);
    await tester.pump(const Duration(milliseconds: 500));
    expect(m.countingIn, isFalse);
    expect(m.running, isTrue);
    await tester.pump(const Duration(milliseconds: 500 * 4));
    expect(turns, 1);
    m.toggle();
    // Carried on into the next piece: no count-in.
    m.toggle(withCountIn: false);
    expect(m.countingIn, isFalse);
    m.toggle();
  });

  test('autoturn steps by whole bars', () {
    final m = Metronome()..setBeatsPerBar(3);
    addTearDown(m.dispose);
    expect(m.beatsPerPage, 64);
    m.stepAutoturnBars(1);
    expect(m.beatsPerPage, 66);
    m.stepAutoturnBars(1);
    expect(m.beatsPerPage, 69);
    m
      ..setAutoturn(beats: 64)
      ..stepAutoturnBars(-1);
    expect(m.beatsPerPage, 63);
    m.stepAutoturnBars(-1);
    expect(m.beatsPerPage, 60);
    m
      ..setAutoturn(beats: 3)
      ..stepAutoturnBars(-1);
    expect(m.beatsPerPage, 3);
  });

  testWidgets('autoturn turns the page every set number of beats', (
    tester,
  ) async {
    var turns = 0;
    final m = Metronome()
      ..onAutoTurn = (() => turns++)
      ..setBpm(120)
      ..setAutoturn(on: true, beats: 6)
      ..toggle();
    addTearDown(m.dispose);
    await tester.pump(const Duration(milliseconds: 500 * 12 + 10));
    expect(turns, 2);
    m.toggle();
  });

  testWidgets('settings from sync change the beat of a running metronome', (
    tester,
  ) async {
    final m = Metronome()
      ..setBpm(60)
      ..setSound(false)
      ..toggle();
    addTearDown(m.dispose);
    await tester.pump(const Duration(milliseconds: 1010));
    expect(m.beatsCounted, 1);
    m.restore({'bpm': 120, 'sound': false});
    await tester.pump(const Duration(milliseconds: 2010));
    expect(m.beatsCounted, 5);
    // Nothing new: the beat isn't started over.
    await tester.pump(const Duration(milliseconds: 300));
    m.restore({'bpm': 120});
    await tester.pump(const Duration(milliseconds: 200));
    expect(m.beatsCounted, 6);
    m.toggle();
  });

  testWidgets('a page that ended while the app was held up still turns', (
    tester,
  ) async {
    var turns = 0;
    var now = DateTime(2026);
    final m = Metronome()
      ..onAutoTurn = (() => turns++)
      ..setBpm(120)
      ..setAutoturn(on: true, beats: 4);
    addTearDown(m.dispose);
    withClock(Clock(() => now), m.toggle);
    await tester.pump();
    // The first beat's timer runs 3 s late: five beats were missed.
    now = now.add(const Duration(milliseconds: 3500));
    await tester.pump(const Duration(milliseconds: 500));
    expect(m.beatsCounted, 7);
    expect(turns, 1);
    m.toggle();
  });

  testWidgets('a late turn that closes it leaves nothing ticking', (
    tester,
  ) async {
    var turns = 0;
    var now = DateTime(2026);
    late final Metronome m;
    m = Metronome()
      ..onAutoTurn = (() {
        turns++;
        m.dispose();
      })
      ..setBpm(120)
      ..setAutoturn(on: true, beats: 4);
    withClock(Clock(() => now), m.toggle);
    await tester.pump();
    now = now.add(const Duration(milliseconds: 3500));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(seconds: 5));
    expect(turns, 1);
  });
}
