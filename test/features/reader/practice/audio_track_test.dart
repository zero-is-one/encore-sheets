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

  test('speed, semitones and cents are clamped and stepped', () {
    final t = track()..setSpeed(0.1);
    expect(t.speed, 0.25);
    t.setSpeed(t.speed + AudioTrack.speedStep);
    expect(t.speed, closeTo(0.3, 1e-9));
    t.setSpeed(9);
    expect(t.speed, 2);
    t.setPitch(-20);
    expect(t.pitch, -12);
    t.setPitch(13);
    expect(t.pitch, 12);
    t.setCents(80);
    expect(t.cents, 50);
    expect(t.adjusted, isTrue);
    t.resetAdjustments();
    expect((t.speed, t.pitch, t.cents), (1.0, 0, 0));
    expect(t.adjusted, isFalse);
  });

  test('semitones and cents make one pitch ratio', () {
    expect(AudioTrack.pitchFactor(0, 0), 1);
    expect(AudioTrack.pitchFactor(12, 0), closeTo(2, 1e-9));
    expect(AudioTrack.pitchFactor(1, 0), AudioTrack.pitchFactor(0, 100));
    expect(AudioTrack.pitchFactor(-2, -50), lessThan(1));
  });

  test('volume stays between silent and full', () {
    final t = track()..setVolume(1.4);
    expect(t.volume, 1);
    t.setVolume(-1);
    expect(t.volume, 0);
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

  test("a loop's end at the very start is ignored", () {
    final t = track()..setLoopEnd(Duration.zero);
    expect((t.loopA, t.loopB, t.looping), (null, null, false));
  });

  test('switching the loop off keeps its points; skip back follows it', () {
    final t = track()
      ..setLoopStart(const Duration(seconds: 12))
      ..setLoopEnd(const Duration(seconds: 82))
      ..seek(const Duration(seconds: 50))
      ..skipBack();
    expect(t.position, const Duration(seconds: 12));
    t
      ..setLoopOn(false)
      ..seek(const Duration(seconds: 50));
    expect(t.looping, isFalse);
    expect(t.hasLoopPoints, isTrue);
    t.skipBack();
    expect(t.position, Duration.zero);
    // The end can't go before the start.
    t
      ..setLoopOn(true)
      ..setLoopEnd(const Duration(seconds: 5));
    expect(t.loopB, const Duration(seconds: 82));
  });

  test('the Loop button marks A, then B, then switches the loop', () {
    // An "off" from before (the old button flipped it with no points)
    // can't keep a new loop from playing.
    final t = track()
      ..setLoopOn(false)
      ..seek(const Duration(seconds: 20))
      ..tapLoop();
    expect(t.loopA, const Duration(seconds: 20));
    expect(t.loopB, isNull);
    // Not after A: A moves instead.
    t
      ..seek(const Duration(seconds: 15))
      ..tapLoop();
    expect(t.loopA, const Duration(seconds: 15));
    expect(t.loopB, isNull);
    t
      ..seek(const Duration(seconds: 40))
      ..tapLoop();
    expect(t.loopB, const Duration(seconds: 40));
    expect(t.looping, isTrue);
    t.tapLoop();
    expect(t.looping, isFalse);
    expect(t.hasLoopPoints, isTrue);
    t.tapLoop();
    expect(t.looping, isTrue);
  });

  test('page turns are learnt while playing, once per page', () {
    final t = track()..clearCues();
    t.addCue(2); // Not playing: ignored.
    expect(t.cues, isEmpty);
    t
      ..play()
      ..seek(const Duration(seconds: 40))
      ..addCue(2)
      ..seek(const Duration(seconds: 50))
      ..addCue(2) // Already learnt: kept.
      ..addCue(3);
    expect(t.cues.map((c) => (c.page, c.at.inSeconds)), [(2, 40), (3, 50)]);
    t.setTurnPages(false);
    t.addCue(4);
    expect(t.cues, hasLength(2));
    t.pause();
  });

  test('following cues turns pages only with Turn pages on', () {
    final t = track();
    final turned = <int>[];
    t
      ..onCue = turned.add
      ..advance(const Duration(seconds: 50));
    expect(turned, [2]);
    t
      ..setTurnPages(false)
      ..advance(const Duration(seconds: 45));
    expect(turned, [2]);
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

  test('moving or clearing the loop is saved', () {
    var saves = 0;
    final t = track()
      ..seek(const Duration(seconds: 10))
      ..setLoopA()
      ..seek(const Duration(seconds: 20))
      ..setLoopB()
      ..onSaved = () => saves++;
    t.setLoopStart(const Duration(seconds: 5));
    expect(saves, 1);
    t.setLoopEnd(const Duration(seconds: 25));
    expect(saves, 2);
    t.clearLoop();
    expect(saves, 3);
  });

  test('the loop turns back to the page A is on, with Turn pages on', () {
    final t = track();
    final turned = <int>[];
    t
      ..setLoopStart(const Duration(seconds: 60))
      ..setLoopEnd(const Duration(seconds: 100))
      ..seek(const Duration(seconds: 90))
      ..onCue = turned.add
      ..advance(const Duration(seconds: 5));
    expect(turned, [3]);
    t.advance(const Duration(seconds: 6));
    expect(t.position, const Duration(seconds: 61));
    expect(turned, [3, 2]);
    // Off, or with both ends on one page, nothing turns.
    t
      ..setTurnPages(false)
      ..seek(const Duration(seconds: 95))
      ..advance(const Duration(seconds: 6));
    t
      ..setTurnPages(true)
      ..setLoopEnd(const Duration(seconds: 70))
      ..seek(const Duration(seconds: 65))
      ..advance(const Duration(seconds: 6));
    expect(turned, [3, 2]);
  });

  test('a loop from before the first learnt turn goes back a page', () {
    final turned = <int>[];
    final t = track()
      ..clearCues()
      ..play()
      ..seek(const Duration(seconds: 30))
      ..addCue(2)
      ..setLoopStart(const Duration(seconds: 20))
      ..setLoopEnd(const Duration(seconds: 40))
      ..onCue = turned.add
      ..advance(const Duration(seconds: 11));
    t.pause();
    expect(turned, [1]);
  });

  test('a turn made by following a cue is not learnt', () {
    final t = track()
      ..clearCues()
      ..play()
      ..seek(const Duration(seconds: 40))
      ..addCue(2)
      ..seek(Duration.zero);
    // Two pages: page 2's cue shows the spread page 1 is on.
    t
      ..onCue = ((_) => t.addCue(1))
      ..advance(const Duration(seconds: 50))
      ..pause();
    expect(t.cues.map((c) => c.page), [2]);
  });
}
