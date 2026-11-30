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

  testWidgets('count in stops after the set measures', (tester) async {
    final m = Metronome()
      ..setBpm(120)
      ..setBeatsPerBar(4)
      ..setCountIn(on: true, measures: 2)
      ..setMode(MetronomeMode.audible);
    addTearDown(m.dispose);
    await tester.pump(const Duration(milliseconds: 500 * 7 + 10));
    expect(m.running, isTrue);
    await tester.pump(const Duration(milliseconds: 500));
    expect(m.running, isFalse);
  });

  testWidgets('autoturn turns the page every set number of beats', (
    tester,
  ) async {
    var turns = 0;
    final m = Metronome()
      ..onAutoTurn = (() => turns++)
      ..setBpm(120)
      ..setAutoturn(on: true, beats: 6)
      ..setMode(MetronomeMode.visible);
    addTearDown(m.dispose);
    await tester.pump(const Duration(milliseconds: 500 * 12 + 10));
    expect(turns, 2);
    m.setMode(MetronomeMode.off);
  });
}
