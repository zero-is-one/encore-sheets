import 'package:encore_sheets/features/reader/practice/audio/mic.dart';
import 'package:encore_sheets/features/reader/practice/practice_tools.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:record/record.dart';

class _Ear extends PitchListener {
  int stops = 0;

  @override
  Future<bool> start(void Function(double? hz) onPitch) async => true;

  @override
  Future<void> stop() async => stops++;
}

void main() {
  testWidgets('the tuner stops when its microphone goes', (tester) async {
    final ear = _Ear();
    final tools = PracticeTools(ear: ear);
    await tools.listen(true);
    ear.onState!(RecordState.pause);
    await tester.pump(const Duration(seconds: 1));
    ear.onState!(RecordState.record);
    await tester.pump(const Duration(seconds: 5));
    expect((tools.listening, ear.stops), (true, 0));

    ear.onState!(RecordState.pause);
    await tester.pump(const Duration(seconds: 5));
    expect((tools.listening, ear.stops), (false, 1));

    await tools.listen(true);
    ear.onState!(RecordState.stop);
    await tester.pump(const Duration(milliseconds: 1));
    expect((tools.listening, ear.stops), (false, 2));
    tools.dispose();
  });

  test('stopping a recording adds it at the end', () {
    final t = PracticeTools();
    addTearDown(t.dispose);
    final a = t.audio;
    final before = a.takes.length;
    a
      ..toggleRecording()
      ..toggleRecording();
    expect(a.recording, isNull);
    expect(a.takes, hasLength(before + 1));
    expect(a.takes.last.name, 'Recording ${before + 1}');
    expect(a.sources.last.name, 'Recording ${before + 1}');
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

  test('the fifth plays along, pure and named after the note', () {
    final t = PracticeTools();
    addTearDown(t.dispose);
    expect(t.toneNames, ['A4']);
    t.toggleToneFifth();
    expect(t.toneNames, ['A4', 'E5']);
    expect(t.toneFifthHz, closeTo(660, 0.001));
    for (final (note, fifth) in [
      (0, 'G4'),
      (1, 'G♯4'),
      (4, 'B4'),
      (5, 'C5'),
      (8, 'E♭5'),
      (11, 'F♯5'),
    ]) {
      t.setToneNote(note);
      expect(t.toneNames.last, fifth);
    }
    t.toggleToneFifth();
    expect(t.toneNames, ['B4']);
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
      ..setToneOctave(3)
      ..toggleToneFifth();
    final b = PracticeTools();
    addTearDown(b.dispose);
    b.metronome.restore(a.metronome.toJson());
    b.restoreTuner(a.tunerJson());
    expect(b.metronome.toJson(), a.metronome.toJson());
    expect(b.tunerJson(), a.tunerJson());
    expect(b.toneNames, ['D3', 'A3']);
    // Saved before there was a fifth: off.
    final c = PracticeTools();
    addTearDown(c.dispose);
    c.restoreTuner({'reference': 440, 'note': 2, 'octave': 3});
    expect(c.toneFifth, isFalse);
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
    // Page turns are learnt while playing, for pages with no cue yet.
    t
      ..toggleTrack()
      ..addCue(7);
    expect(t.track.cues.map((c) => c.page), contains(7));
    t.toggleTrack();
  });

  test('a track set to keep playing plays on in the next score', () async {
    final a = PracticeTools();
    a.toggleTrack();
    // Off: opening another score stops it.
    expect(a.handOnPlaying(), isNull);
    a.track.setKeepPlaying(true);
    final playing = a.track;
    final handed = a.handOnPlaying();
    expect(handed, same(playing));
    expect(handed!.onCue, isNull);
    a.dispose();
    expect(handed.playing, isTrue);

    final b = PracticeTools(carried: handed);
    addTearDown(b.dispose);
    expect(b.carried, same(handed));
    expect(b.track, isNot(same(handed)));
    expect(b.trackPlaying, isTrue);
    expect(b.isRunning(PracticeTool.audio), isTrue);
    expect(b.playingName, handed.name);
    // This score's page turns aren't learnt by it.
    b.addCue(9);
    expect(handed.cues.map((c) => c.page), isNot(contains(9)));
    // The audio button stops it.
    b.toggleTrack();
    expect(b.carried, isNull);
    expect(b.trackPlaying, isFalse);
    expect(handed.playing, isFalse);
    await Future<void>.delayed(Duration.zero);
  });

  test('a replaced reader hands its playing track to the new one', () {
    final old = PracticeTools();
    final next = PracticeTools();
    addTearDown(next.dispose);
    old
      ..toggleTrack()
      ..track.setKeepPlaying(true);
    final playing = old.track;
    old.dispose();
    expect(next.carried, same(playing));
    // Playing this score's own audio takes over.
    next.track.play();
    expect(next.carried, isNull);
    expect(playing.playing, isFalse);
    next.track.pause();
  });

  test('a new recording is numbered past the highest, not the count', () {
    Take take(String name) => (name: name, length: Duration.zero, path: null);
    expect(nextTakeName(const []), 'Recording 1');
    // Recording 1 deleted from 1 to 3.
    expect(
      nextTakeName([take('Recording 3'), take('Recording 2')]),
      'Recording 4',
    );
    expect(nextTakeName([take('Warm-up')]), 'Recording 1');
  });
}
