import 'package:encore_sheets/features/reader/practice/practice_tools.dart';
import 'package:flutter_test/flutter_test.dart';

import 'player_fake.dart';

void main() {
  AudioTrack track() {
    final t = AudioTrack()
      ..setVoices([
        AudioVoice(
          key: 'a',
          name: AudioTrack.sampleName,
          length: AudioTrack.sampleLength,
          cues: [...AudioTrack.sampleCues],
        ),
      ]);
    addTearDown(t.dispose);
    return t;
  }

  test('has the audio given, with its page turns', () {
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

  test('seeking stays within the audio', () {
    final t = track()..seek(const Duration(seconds: -10));
    expect(t.position, Duration.zero);
    t.seek(const Duration(minutes: 9));
    expect(t.position, t.length);
  });

  test('the A–B loop wraps from B back to A', () {
    final t = track()
      ..makeLoop(const Duration(seconds: 20), const Duration(seconds: 30))
      ..seek(const Duration(seconds: 28))
      ..advance(const Duration(seconds: 4));
    expect(t.looping, isTrue);
    expect(t.position, const Duration(seconds: 22));
    t.clearLoop();
    expect(t.looping, isFalse);
  });

  test("a loop's end is nothing without a loop", () {
    final t = track()..setLoopEnd(Duration.zero);
    expect((t.loopA, t.loopB, t.looping), (null, null, false));
  });

  test("a loop's end moved behind the play head takes it to the start", () {
    final t = track()
      ..makeLoop(const Duration(seconds: 20), const Duration(seconds: 40))
      ..seek(const Duration(seconds: 35))
      ..setLoopEnd(const Duration(seconds: 36));
    expect(t.position, const Duration(seconds: 35));
    t.setLoopEnd(const Duration(seconds: 30));
    expect(t.position, const Duration(seconds: 20));
    // Outside the loop it stays where it is.
    t
      ..seek(const Duration(seconds: 50))
      ..setLoopEnd(const Duration(seconds: 25));
    expect(t.position, const Duration(seconds: 50));
  });

  test('one after another, the loop stays in the audio it was in', () {
    AudioVoice voice(String name, int seconds) => AudioVoice(
      key: name,
      name: name,
      length: Duration(seconds: seconds),
    );
    final voices = [voice('short', 90), voice('long', 200)];
    final t = AudioTrack()
      ..setVoices(voices)
      ..makeLoop(const Duration(seconds: 150), const Duration(seconds: 160))
      ..seek(const Duration(seconds: 152))
      ..setVoices(voices, inOrder: true);
    addTearDown(t.dispose);
    expect(t.name, 'long');
    expect(t.position, const Duration(seconds: 90 + 152));
    expect(t.loopA, const Duration(seconds: 90 + 150));
    expect(t.loopB, const Duration(seconds: 90 + 160));
    // One that begins while both sound, too.
    t
      ..setVoices(voices)
      ..makeLoop(const Duration(seconds: 80), const Duration(seconds: 100))
      ..seek(const Duration(seconds: 85))
      ..setVoices(voices, inOrder: true);
    expect(t.position, const Duration(seconds: 90 + 85));
    expect(t.loopA, const Duration(seconds: 90 + 80));
    expect(t.loopB, const Duration(seconds: 90 + 100));
  });

  test('a loop keeps to its audio as the real lengths are found', () async {
    Duration ms(int n) => Duration(milliseconds: n);
    // In order or not, the lengths said and found, the loop, and where it
    // is then.
    for (final (inOrder, said, found, loop, then) in [
      // Across two, and three.
      (true, [15000, 60000], [15400, 60000], (12000, 25000), (12000, 25400)),
      (
        true,
        [9000, 9000, 9000],
        [9000, 9400, 9000],
        (5000, 20000),
        (5000, 20400),
      ),
      // To the end of one that's shorter than it said.
      (true, [15000, 60000], [14600, 60000], (5000, 15000), (5000, 14600)),
      (false, [15000], [14600], (5000, 15000), (5000, 14600)),
      (false, [15000], [15400], (5000, 15000), (5000, 15000)),
    ]) {
      final t = AudioTrack(
        testPlayer: (path) => FakePlayer(ms(found[int.parse(path)])),
      );
      addTearDown(t.dispose);
      t
        ..setVoices([
          for (final (i, n) in said.indexed)
            AudioVoice(key: '$i', name: '$i', path: '$i', length: ms(n)),
        ], inOrder: inOrder)
        ..makeLoop(ms(loop.$1), ms(loop.$2));
      await pumpEventQueue();
      expect((t.loopA, t.loopB), (ms(then.$1), ms(then.$2)), reason: '$loop');
    }
  });

  test('a loop across two goes when they no longer follow each other', () {
    AudioVoice voice(String name) =>
        AudioVoice(key: name, name: name, length: const Duration(seconds: 60));
    final [a, b, c] = [voice('a'), voice('b'), voice('c')];
    final t = AudioTrack()
      ..setVoices([a, b, c], inOrder: true)
      ..makeLoop(const Duration(seconds: 50), const Duration(seconds: 70));
    addTearDown(t.dispose);
    t.setVoices([a, c, b], inOrder: true);
    expect(t.hasLoopPoints, isFalse);
  });

  test('switching the loop off keeps its points; skip back follows it', () {
    final t = track()
      ..makeLoop(const Duration(seconds: 12), const Duration(seconds: 82))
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
    expect(t.loopB, const Duration(seconds: 13));
  });

  test('the Loop button loops the next ten seconds, then switches it', () {
    // An "off" from before can't keep a new loop from playing.
    final t = track()
      ..setLoopOn(false)
      ..seek(const Duration(seconds: 20))
      ..tapLoop();
    expect(t.loopA, const Duration(seconds: 20));
    expect(t.loopB, const Duration(seconds: 30));
    expect(t.looping, isTrue);
    t.tapLoop();
    expect(t.looping, isFalse);
    expect(t.hasLoopPoints, isTrue);
    t.tapLoop();
    expect(t.looping, isTrue);
    // Near the end, the last ten.
    t
      ..clearLoop()
      ..seek(t.length - const Duration(seconds: 3))
      ..tapLoop();
    expect(t.loopB, t.length);
    expect(t.loopA, t.length - AudioTrack.newLoop);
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

  test("a page turned in the loop's rest is not learnt", () {
    final t = track()
      ..clearCues()
      ..setRest(const Duration(seconds: 3))
      ..makeLoop(const Duration(seconds: 20), const Duration(seconds: 30))
      ..seek(const Duration(seconds: 28))
      ..play()
      ..advance(const Duration(seconds: 3));
    expect(t.restLeft, greaterThan(Duration.zero));
    t
      ..addCue(3)
      ..pause();
    expect(t.cues, isEmpty);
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

  test('with nothing ticked nothing plays', () {
    final t = track()..setVoices(const []);
    expect(t.linked, isFalse);
    t.play();
    expect(t.playing, isFalse);
    expect(t.name, isNull);
  });

  test('moving or clearing the loop is saved', () {
    var saves = 0;
    final t = track()
      ..makeLoop(const Duration(seconds: 10), const Duration(seconds: 20))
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
      ..makeLoop(const Duration(seconds: 60), const Duration(seconds: 100))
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
      ..makeLoop(const Duration(seconds: 20), const Duration(seconds: 40))
      ..seek(const Duration(seconds: 30))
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
