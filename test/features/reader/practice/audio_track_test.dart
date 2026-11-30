import 'package:encore_sheets/features/reader/practice/practice_tools.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  AudioTrack track() {
    final t = AudioTrack();
    addTearDown(t.dispose);
    return t;
  }

  test('starts linked to the sample with its cues', () {
    final t = track();
    expect(t.name, 'Gould 1981');
    expect(formatDuration(t.length), '3:05');
    expect(t.cues.map((c) => c.page), [1, 2, 3]);
    expect(t.cues[1].at, const Duration(seconds: 48));
  });

  test('advancing is scaled by speed and stops at the end', () {
    final t = track()..setSpeed(1.5);
    t.advance(const Duration(seconds: 10));
    expect(t.position, const Duration(seconds: 15));
    t
      ..play()
      ..advance(const Duration(minutes: 5));
    expect(t.position, t.length);
    expect(t.playing, isFalse);
  });

  test('speed and pitch are clamped and stepped', () {
    final t = track()..setSpeed(0.1);
    expect(t.speed, 0.5);
    t.setSpeed(t.speed + AudioTrack.speedStep);
    expect(t.speed, closeTo(0.55, 1e-9));
    t.setSpeed(9);
    expect(t.speed, 1.5);
    t.setPitch(-10);
    expect(t.pitch, -6);
    t.setPitch(7);
    expect(t.pitch, 6);
  });

  test('skip and seek stay within the track', () {
    final t = track()..skip(-AudioTrack.skipBy);
    expect(t.position, Duration.zero);
    t.seek(const Duration(minutes: 9));
    expect(t.position, t.length);
  });

  test('the A–B loop wraps from B back to A', () {
    final t = track()
      ..seek(const Duration(seconds: 20))
      ..setLoopA()
      ..seek(const Duration(seconds: 10))
      ..setLoopB(); // Before A: ignored.
    expect(t.loopB, isNull);
    t
      ..seek(const Duration(seconds: 30))
      ..setLoopB()
      ..seek(const Duration(seconds: 28))
      ..advance(const Duration(seconds: 4));
    expect(t.looping, isTrue);
    expect(t.position, const Duration(seconds: 22));
    t.clearLoop();
    expect(t.looping, isFalse);
  });

  test('page cues are recorded only while recording', () {
    final t = track()..addCue(4);
    expect(t.cues, hasLength(3));
    t
      ..seek(const Duration(seconds: 5))
      ..toggleRecordingCues(page: 1)
      ..seek(const Duration(seconds: 40))
      ..addCue(2)
      ..seek(const Duration(seconds: 50))
      ..addCue(2); // Re-recording a page replaces its cue.
    expect(t.cues.map((c) => (c.page, c.at.inSeconds)), [(1, 5), (2, 50)]);
    t.toggleRecordingCues();
    expect(t.recordingCues, isFalse);
  });

  test('unlinking clears the track; linking brings the sample back', () {
    final t = track()..unlink();
    expect(t.linked, isFalse);
    t.play();
    expect(t.playing, isFalse);
    t.link();
    expect(t.linked, isTrue);
    expect(t.cues, hasLength(3));
  });
}
