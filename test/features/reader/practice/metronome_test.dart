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
      ..setMeter(4)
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
    final m = Metronome()..setMeter(3);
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

  testWidgets('a subdivision splits each beat, and leaves the beats alone', (
    tester,
  ) async {
    final m = Metronome()
      ..setBpm(60)
      ..setSubdivision(4)
      ..toggle();
    addTearDown(m.dispose);
    final parts = <(int, int)>[];
    for (var i = 0; i < 9; i++) {
      await tester.pump(Duration(milliseconds: i == 0 ? 10 : 250));
      parts.add((m.beatsCounted, m.part.value));
    }
    expect(parts, [
      for (var b = 0; b < 2; b++)
        for (var p = 0; p < 4; p++) (b, p),
      (2, 0),
    ]);
    // Changed mid-beat, it joins in where the beat is.
    await tester.pump(const Duration(milliseconds: 600));
    m.setSubdivision(2);
    expect((m.beatsCounted, m.part.value), (2, 1));
    await tester.pump(const Duration(milliseconds: 400));
    expect((m.beatsCounted, m.part.value), (3, 0));
    m.setSubdivision(1);
    await tester.pump(const Duration(milliseconds: 700));
    expect((m.beatsCounted, m.part.value), (3, 0));
    m.toggle();
  });

  test('the subdivision is saved, and stays between 1 and 4', () {
    final m = Metronome()..setSubdivision(3);
    final other = Metronome()..restore(m.toJson());
    addTearDown(m.dispose);
    addTearDown(other.dispose);
    expect(other.subdivision, 3);
    // Saved before there were any: the beats only.
    final old = Metronome()..restore({'bpm': 90, 'meter': 3});
    addTearDown(old.dispose);
    expect(old.subdivision, 1);
    old.restore({'subdivision': 9});
    expect(old.subdivision, 4);
  });

  test('6/8 counts dotted quarters at the same speed', () {
    final m = Metronome()
      ..setMeter(6)
      ..setBpm(180)
      ..setAutoturn(beats: 96);
    addTearDown(m.dispose);
    expect(
      (m.unit, m.beatsPerBar, m.tempoName),
      (BeatUnit.eighth, 6, 'Adagio'),
    );
    m
      ..setSubdivision(2)
      ..setDottedBeat(true);
    expect(
      (m.unit, m.beatsPerBar, m.tempoName),
      (BeatUnit.dottedQuarter, 2, 'Adagio'),
    );
    expect((m.bpm, m.subdivision, m.beatsPerPage), (60, 6, 32));
    expect(m.limitedFrom, isNull);
    m
      ..stepAutoturnBars(1)
      ..setSubdivision(3)
      ..setDottedBeat(false);
    expect((m.bpm, m.subdivision, m.beatsPerPage), (180, 1, 102));
  });

  test('switched straight back, the tempo is as it was', () {
    final m = Metronome()
      ..setMeter(6)
      ..setBpm(100)
      ..setSubdivision(4);
    addTearDown(m.dispose);
    m.setDottedBeat(true);
    expect((m.bpm, m.subdivision, m.beatsPerPage), (33, 6, 22));
    m.setDottedBeat(false);
    expect((m.bpm, m.subdivision, m.beatsPerPage), (100, 4, 64));
    // Set since, it's worked out again.
    m
      ..setDottedBeat(true)
      ..setBpm(34)
      ..setDottedBeat(false);
    expect(m.bpm, 102);
  });

  test('a switch past the limits says what the tempo was', () {
    final m = Metronome()
      ..setMeter(9)
      ..setTempo(120, dotted: true);
    addTearDown(m.dispose);
    m.setDottedBeat(false);
    expect(m.bpm, 240);
    expect(
      (m.limitedFrom?.unit, m.limitedFrom?.bpm),
      (BeatUnit.dottedQuarter, 120),
    );
    m.setDottedBeat(true);
    expect((m.bpm, m.limitedFrom), (120, null));
    m
      ..setTempo(60, dotted: false)
      ..setDottedBeat(true);
    expect(m.bpm, 30);
    expect(m.limitedFrom?.bpm, 60);
    m.setBpm(31);
    expect(m.limitedFrom, isNull);
  });

  test('only 6/8, 9/8 and 12/8 have the choice, which they keep', () {
    final m = Metronome()
      ..setMeter(6)
      ..setTempo(100, dotted: true)
      ..setSubdivision(3)
      ..setMeter(7);
    addTearDown(m.dispose);
    expect((m.unit, m.beatsPerBar, m.bpm), (BeatUnit.eighth, 7, 100));
    m.setDottedBeat(false);
    m.setMeter(4);
    expect((m.unit, m.beatsPerBar, m.bpm), (BeatUnit.quarter, 4, 100));
    m.setMeter(12);
    expect((m.unit, m.beatsPerBar, m.bpm), (BeatUnit.dottedQuarter, 4, 100));
  });

  test('the beat is saved; older tempos stay in eighths', () {
    final m = Metronome()
      ..setMeter(6)
      ..setTempo(120, dotted: true)
      ..setSubdivision(6);
    final other = Metronome()..restore(m.toJson());
    addTearDown(m.dispose);
    addTearDown(other.dispose);
    expect((other.unit, other.bpm, other.subdivision), (m.unit, 120, 6));
    final old = Metronome()..restore({'bpm': 180, 'meter': 6});
    addTearDown(old.dispose);
    expect((old.unit, old.bpm), (BeatUnit.eighth, 180));
    // Another app's tempo that's too fast for eighths.
    old.restore({'bpm': 360, 'meter': 6});
    expect((old.unit, old.bpm), (BeatUnit.dottedQuarter, 120));
    final quarters = Metronome()..restore({'bpm': 360, 'meter': 4});
    addTearDown(quarters.dispose);
    expect((quarters.unit, quarters.bpm), (BeatUnit.quarter, 240));
  });

  testWidgets('switched while it runs, the page still turns in time', (
    tester,
  ) async {
    var turns = 0;
    final m = Metronome()
      ..onAutoTurn = (() => turns++)
      ..setMeter(6)
      ..setBpm(180)
      ..setAutoturn(on: true, beats: 12)
      ..toggle();
    addTearDown(m.dispose);
    // Six eighths, half the page, take two seconds.
    await tester.pump(const Duration(milliseconds: 2010));
    expect(m.beatsCounted, 6);
    m.setDottedBeat(true);
    expect((m.beatsCounted, m.beatsPerPage), (2, 4));
    await tester.pump(const Duration(milliseconds: 1500));
    expect(turns, 0);
    await tester.pump(const Duration(milliseconds: 600));
    expect(turns, 1);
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
