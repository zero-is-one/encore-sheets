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
    t
      ..setToneMode(true)
      ..toggleTone()
      ..setToneMode(false);
    expect(t.tonePlaying, isFalse);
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
