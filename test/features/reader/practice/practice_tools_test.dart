import 'package:encore_sheets/features/reader/practice/practice_tools.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('stopping a recording adds it as the newest take', () {
    final t = PracticeTools();
    addTearDown(t.dispose);
    final before = t.takes.length;
    t
      ..toggleRecording()
      ..toggleRecording();
    expect(t.recording, isNull);
    expect(t.takes, hasLength(before + 1));
    expect(t.takes.first.name, 'Take ${before + 1}');
  });

  test('reference tone follows the note, octave and reference pitch', () {
    final t = PracticeTools();
    addTearDown(t.dispose);
    expect(t.toneName, 'A4');
    expect(t.toneHz, closeTo(440, 0.01));
    t
      ..setToneOctave(5)
      ..setReferencePitch(442);
    expect(t.toneHz, closeTo(884, 0.01));
    t.setToneNote(0); // C5
    expect(t.toneHz, closeTo(525.6, 0.1));
    t.toggleTone();
    expect(t.tonePlaying, isTrue);
    t.toggleTone();
    expect(t.tonePlaying, isFalse);
  });

  test('the reference tone starts on the score key’s tonic', () {
    expect(PracticeTools.tonicOf('B♭ major'), 10);
    expect(PracticeTools.tonicOf('F# minor'), 6);
    expect(PracticeTools.tonicOf('Eb'), 3);
    expect(PracticeTools.tonicOf('C♭ major'), 11);
    expect(PracticeTools.tonicOf(''), isNull);
    expect(PracticeTools.tonicOf('Cm'), 0);
    expect(PracticeTools.tonicOf('Dorian'), isNull);
    final t = PracticeTools(key: 'D major');
    addTearDown(t.dispose);
    expect(t.toneName, 'D4');
  });

  test('metronome and tuner settings round-trip through JSON', () {
    final a = PracticeTools();
    addTearDown(a.dispose);
    a.metronome
      ..setBpm(72)
      ..setBeatsPerBar(6)
      ..setFlash(true)
      ..setCountIn(on: true, bars: 4)
      ..setAutoturn(on: true, beats: 32);
    a
      ..setReferencePitch(442)
      ..setToneNote(2)
      ..setToneOctave(3);
    final b = PracticeTools();
    addTearDown(b.dispose);
    b.metronome.restore(a.metronome.toJson());
    b.restoreTuner(a.tunerJson());
    expect(b.metronome.toJson(), a.metronome.toJson());
    expect(b.tunerJson(), a.tunerJson());
    expect(b.toneName, 'D3');
  });

  test('metronome reports setting changes, not beats', () {
    final m = Metronome();
    addTearDown(m.dispose);
    var changes = 0;
    m.onSettingsChanged = () => changes++;
    m
      ..setBpm(90)
      ..setSound(false)
      ..toggle()
      ..toggle();
    expect(changes, 2);
  });

  test('durations read as m:ss', () {
    expect(formatDuration(const Duration(minutes: 1, seconds: 5)), '1:05');
  });

  test('toggleTrack plays and pauses; addCue passes page turns on', () {
    final t = PracticeTools();
    addTearDown(t.dispose);
    var notified = 0;
    t
      ..addListener(() => notified++)
      ..toggleTrack();
    expect(t.trackPlaying, isTrue);
    t.toggleTrack();
    expect(t.trackPlaying, isFalse);
    expect(notified, greaterThan(0));
    t
      ..track.toggleRecordingCues()
      ..addCue(7);
    expect(t.track.cues.single.page, 7);
  });
}
