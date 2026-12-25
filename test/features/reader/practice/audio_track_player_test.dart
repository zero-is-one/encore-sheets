import 'dart:async';

import 'package:encore_sheets/features/reader/practice/practice_tools.dart';
import 'package:flutter_test/flutter_test.dart';

import 'player_fake.dart';

Duration s(num seconds) => Duration(milliseconds: (seconds * 1000).round());

/// At [t], give or take a tick.
Matcher near(num t, [num by = 0.15]) => isA<Duration>().having(
  (d) => (d - s(t)).inMilliseconds.abs(),
  'ms off ${s(t)}',
  lessThanOrEqualTo(by * 1000),
);

void main() {
  AudioVoice voice(String name, num length, {num start = 0}) => AudioVoice(
    key: name,
    name: name,
    path: '$name.mp3',
    length: s(length),
    start: s(start),
  );

  group('one audio', () {
    late FakePlayer player;
    late AudioTrack track;

    setUp(() async {
      player = FakePlayer(s(60));
      track = AudioTrack(testPlayer: (_) => player)
        ..setVoices([voice('a', 60)]);
      addTearDown(track.dispose);
      await pumpEventQueue();
    });

    test('playing and pausing in quick turns ends where it was left', () async {
      track.play();
      await pumpEventQueue();
      expect((track.playing, player.playing), (true, true));
      track
        ..pause()
        ..play();
      await pumpEventQueue();
      expect((track.playing, player.playing), (true, true));
      track
        ..pause()
        ..play()
        ..pause();
      await pumpEventQueue();
      expect((track.playing, player.playing), (false, false));
    });

    test('paused by the system, it shows paused; played on, playing', () async {
      track.play();
      await pumpEventQueue();
      player.system(plays: false);
      await pumpEventQueue();
      expect((track.playing, track.heldBySystem), (false, true));
      player.system(plays: true);
      await pumpEventQueue();
      expect((track.playing, track.heldBySystem), (true, false));

      // Headphones pulled out: the next tap plays.
      player.system(plays: false);
      await pumpEventQueue();
      track.toggle();
      await pumpEventQueue();
      expect((track.playing, player.playing), (true, true));
    });

    test('paused by the user during a call, it stays paused', () async {
      track.play();
      await pumpEventQueue();
      player.system(plays: false);
      await pumpEventQueue();
      track.pause();
      player.system(plays: true);
      await pumpEventQueue();
      expect((track.playing, player.playing), (false, false));
    });

    test('at the end it stops there, and Play starts over', () async {
      track.play();
      await pumpEventQueue();
      player.complete();
      await pumpEventQueue();
      expect((track.playing, player.playing), (false, false));
      expect(track.position, track.length);
      track.play();
      await pumpEventQueue();
      expect(player.seeks.last, Duration.zero);
      expect(track.playing, isTrue);
    });

    test('a loop up to the very end goes round again', () async {
      track
        ..makeLoop(s(30), s(60))
        ..play();
      await pumpEventQueue();
      player.complete();
      await pumpEventQueue();
      expect(player.seeks.last, s(30));
      expect((track.playing, player.playing), (true, true));
    });
  });

  test('it plays once the system lets it, and not at all if not', () async {
    final player = FakePlayer(s(60));
    var asked = Completer<bool>();
    final track = AudioTrack(
      testPlayer: (_) => player,
      testMayPlay: () => asked.future,
    )..setVoices([voice('a', 60)]);
    addTearDown(track.dispose);
    track.play();
    await pumpEventQueue();
    expect(player.playing, isFalse);
    asked.complete(true);
    await pumpEventQueue();
    expect((track.playing, player.playing), (true, true));

    // Asked again each time, but not to jump.
    asked = Completer();
    track.seek(s(10));
    await pumpEventQueue();
    expect(player.playing, isTrue);
    track
      ..pause()
      ..play();
    asked.complete(false);
    await pumpEventQueue();
    expect((track.playing, player.playing), (false, false));
  });

  testWidgets('another window sounding ends the rest of a loop', (
    tester,
  ) async {
    final player = FakePlayer(s(60));
    final track = AudioTrack(testPlayer: (_) => player)
      ..setVoices([voice('a', 60)])
      ..makeLoop(s(1), s(3))
      ..rest = s(2)
      ..seek(s(2));
    await tester.pump();
    track.play();
    for (var i = 0; i < 15; i++) {
      await tester.pump(s(0.1));
    }
    expect((track.playing, player.playing), (true, false));
    track.outputLost();
    for (var i = 0; i < 40; i++) {
      await tester.pump(s(0.1));
    }
    expect((track.playing, player.playing), (false, false));
    track.play();
    await tester.pump(s(0.1));
    expect(player.playing, isTrue);
    track.dispose();
  });

  test('the length found as the file is opened late counts', () async {
    final player = FakePlayer(s(10));
    final track = AudioTrack(testPlayer: (_) => player)
      ..setVoices([voice('a', 10)]);
    addTearDown(track.dispose);
    await pumpEventQueue();
    final told = <Duration>[];
    track
      ..onLength = ((v) => told.add(v.length))
      ..play();
    await pumpEventQueue();
    player.measured(s(14.6));
    await pumpEventQueue();
    expect((track.playing, track.length), (true, s(14.6)));
    expect(told, [s(14.6)]);
  });

  test('Play tries a file that could not be loaded again', () async {
    final player = FakePlayer(s(60))..gone = true;
    final track = AudioTrack(testPlayer: (_) => player)
      ..setVoices([voice('late', 60)])
      ..makeLoop(s(10), s(20))
      ..play();
    addTearDown(track.dispose);
    await pumpEventQueue();
    expect((track.playing, track.failed.single.name), (false, 'late'));

    player.gone = false;
    track.play();
    await pumpEventQueue();
    expect((track.playing, player.playing), (true, true));
    expect(track.failed, isEmpty);
    expect(track.loopB, s(20));
  });

  test('new files start with the first, whichever loads first', () async {
    final players = {
      for (final name in ['a', 'b'])
        '$name.mp3': FakePlayer(s(60))..held = Completer(),
    };
    final track = AudioTrack(testPlayer: (path) => players[path]!)
      ..setVoices([voice('a', 0), voice('b', 0)], inOrder: true)
      ..play();
    addTearDown(track.dispose);
    await pumpEventQueue();
    players['b.mp3']!.held!.complete();
    await pumpEventQueue();
    players['a.mp3']!.held!.complete();
    await pumpEventQueue();
    expect(track.length, s(120));
    expect((track.playing, track.name, track.index), (true, 'a', 0));
    expect(players['a.mp3']!.playing, isTrue);
    expect(players['b.mp3']!.playing, isFalse);
    track.loopFromHere();
    expect(track.looping, isTrue);
  });

  group('several', () {
    late Map<String, FakePlayer> players;
    late AudioTrack track;

    /// Runs [body] on a track of [voices], in the test's own time.
    void run(
      String name,
      List<AudioVoice> Function() voices,
      Future<void> Function(WidgetTester tester) body, {
      bool inOrder = false,
      Set<String> gone = const {},
      Set<String> held = const {},
    }) => testWidgets(name, (tester) async {
      final all = voices();
      players = {
        for (final v in all)
          v.path!: FakePlayer(v.length)
            ..gone = gone.contains(v.name)
            ..held = held.contains(v.name) ? Completer() : null,
      };
      track = AudioTrack(testPlayer: (path) => players[path]!)
        ..setVoices(all, inOrder: inOrder);
      await tester.pump(s(0.01));
      await body(tester);
      track.dispose();
      await tester.pump(s(1));
    });

    FakePlayer of(String name) => players['$name.mp3']!;

    /// [t] seconds go by, a bit at a time as they do.
    Future<void> wait(WidgetTester tester, num t) async {
      for (var i = 0; i < t * 50; i++) {
        await tester.pump(s(0.02));
      }
    }

    /// Plays 'a' (two seconds) together with 'slow' (forty), which is still
    /// loading and of unknown length, until 'a' is over.
    Future<void> waitForSlow(WidgetTester tester) async {
      players['slow.mp3'] = FakePlayer(s(40))..held = Completer();
      track
        ..setVoices([voice('a', 2), voice('slow', 0)])
        ..play();
      await wait(tester, 4);
      expect((track.playing, track.position), (true, s(2)));
    }

    run(
      'together, all sound, and it ends with the longest',
      () => [voice('a', 5), voice('b', 10)],
      (tester) async {
        expect(track.length, s(10));
        track.play();
        await wait(tester, 3);
        expect((of('a').sounding, of('b').sounding), (true, true));
        expect(track.position, near(3));
        expect(of('b').position, near(3));
        await wait(tester, 4);
        expect((of('a').playing, of('b').sounding), (false, true));
        expect(track.position, near(7));
        await wait(tester, 4);
        expect(track.playing, isFalse);
        expect(track.position, s(10));
        // Back where the short one plays, it's heard again.
        track
          ..seek(s(2))
          ..play();
        await wait(tester, 1);
        expect(of('a').position, near(3));
        expect(of('b').position, near(3));
      },
    );

    run(
      'one after another, each starts when the one before is over',
      () => [voice('a', 3), voice('b', 4)],
      inOrder: true,
      (tester) async {
        expect(track.length, s(7));
        track.play();
        await wait(tester, 1);
        expect((of('a').sounding, of('b').playing), (true, false));
        expect((track.name, track.index), ('a', 0));
        await wait(tester, 3);
        expect((of('a').playing, of('b').sounding), (false, true));
        expect(track.name, 'b');
        expect(track.position, near(4, 0.3));
        await wait(tester, 4);
        expect((track.playing, track.position), (false, s(7)));
      },
    );

    run(
      'one that is missing is passed over',
      () => [voice('a', 2), voice('b', 5), voice('c', 5)],
      inOrder: true,
      gone: {'b'},
      (tester) async {
        track.play();
        await wait(tester, 3);
        expect(of('c').sounding, isTrue);
        expect(track.failed.single.name, 'b');
        expect(track.position, near(8, 0.3));
      },
    );

    run(
      'one that never loads holds up nothing that can play',
      () => [voice('a', 90), voice('stuck', 90)],
      held: {'stuck'},
      (tester) async {
        track.play();
        await wait(tester, 2);
        expect(of('a').sounding, isTrue);
        expect(track.failed, isEmpty);
        await wait(tester, 60);
        expect(track.failed.single.name, 'stuck');
      },
    );

    run(
      'one after another, the first that never loads is passed over',
      () => [voice('stuck', 40), voice('a', 40)],
      inOrder: true,
      held: {'stuck'},
      (tester) async {
        track.play();
        await wait(tester, 62);
        expect((track.name, of('a').sounding), ('a', true));
        expect(track.failed.single.name, 'stuck');
      },
    );

    run(
      'one after another, the next is waited for while it loads',
      () => [voice('a', 2), voice('slow', 40)],
      inOrder: true,
      (tester) async {
        track.setVoices([voice('a', 2)]);
        players['slow.mp3'] = FakePlayer(s(40))..held = Completer();
        track
          ..setVoices([voice('a', 2), voice('slow', 0)], inOrder: true)
          ..play();
        await wait(tester, 4);
        expect((track.playing, track.name), (true, 'slow'));
        of('slow').held!.complete();
        await wait(tester, 1);
        expect((track.playing, of('slow').sounding), (true, true));
      },
    );

    run(
      'paused before a jump is done, it stays where it was sent',
      () => [voice('a', 40)],
      (tester) async {
        track.play();
        await wait(tester, 2);
        players['slow.mp3'] = FakePlayer(s(40))..held = Completer();
        track
          ..setVoices([voice('a', 40), voice('slow', 40)])
          ..seek(s(30))
          ..pause();
        expect(track.position, s(30));
        of('slow').held!.complete();
        await wait(tester, 1);
        expect((track.playing, track.position), (false, s(30)));
      },
    );

    run(
      'at the end of the short one, one that still loads is waited for',
      () => [voice('a', 2)],
      (tester) async {
        await waitForSlow(tester);
        of('slow').held!.complete();
        await wait(tester, 1);
        expect((track.playing, of('slow').sounding), (true, true));
        expect(track.length, s(40));
        expect(track.position, near(3, 0.3));
        expect(of('slow').position, near(3, 0.3));
      },
    );

    run(
      'waited for, one that fails or never loads ends it',
      () => [voice('a', 2)],
      (tester) async {
        await waitForSlow(tester);
        of('slow')
          ..gone = true
          ..held!.complete();
        await wait(tester, 0.5);
        expect((track.playing, track.position), (false, s(2)));
        expect(track.failed.single.name, 'slow');
        // Play starts over. This time the loading is given up.
        of('slow').held = Completer();
        track.play();
        await wait(tester, 55);
        expect((track.playing, track.position), (true, s(2)));
        await wait(tester, 6);
        expect((track.playing, track.position), (false, s(2)));
      },
    );

    run(
      'paused while it waits, it stays paused, and Play goes on from there',
      () => [voice('a', 2)],
      (tester) async {
        await waitForSlow(tester);
        track.pause();
        of('slow').held!.complete();
        await wait(tester, 1);
        expect((track.playing, track.position), (false, s(2)));
        expect(of('slow').playing, isFalse);
        track.play();
        await wait(tester, 1);
        expect(of('slow').sounding, isTrue);
        expect(track.position, near(3));
      },
    );

    run(
      'while it waits, a jump and Play play what there is',
      () => [voice('a', 2)],
      (tester) async {
        await waitForSlow(tester);
        track.seek(s(1));
        await wait(tester, 0.5);
        expect(of('a').sounding, isTrue);
        await wait(tester, 1);
        expect((track.playing, track.position), (true, s(2)));
        track
          ..pause()
          ..play();
        await wait(tester, 0.5);
        expect(of('a').sounding, isTrue);
        expect(track.position, near(0.5));
        await wait(tester, 2);
        expect((track.playing, track.position), (true, s(2)));
        of('slow').held!.complete();
        await wait(tester, 1);
        expect(of('slow').sounding, isTrue);
      },
    );

    run(
      'while it waits, a loop goes round, and the slow one joins it',
      () => [voice('a', 2)],
      (tester) async {
        await waitForSlow(tester);
        track.makeLoop(s(0.5), s(2));
        await wait(tester, 4);
        expect(track.times, greaterThan(2));
        expect(of('a').sounding, isTrue);
        of('slow').held!.complete();
        await wait(tester, 3);
        expect((track.loopA, track.loopB), (s(0.5), s(2)));
        expect((of('a').sounding, of('slow').sounding), (true, true));
      },
    );

    run('closed while it waits, it starts nothing', () => [voice('a', 2)], (
      tester,
    ) async {
      players['a.mp3'] = FakePlayer(s(2));
      final other = players['slow.mp3'] = FakePlayer(s(40))..held = Completer();
      final closing = AudioTrack(testPlayer: (path) => players[path]!)
        ..setVoices([voice('a', 2), voice('slow', 0)])
        ..play();
      await wait(tester, 4);
      expect(closing.playing, isTrue);
      closing.dispose();
      other.held!.complete();
      await wait(tester, 1);
      expect(other.playing, isFalse);
    });

    run(
      'one that breaks off midway is reported, and the next plays',
      () => [voice('a', 40), voice('b', 40)],
      inOrder: true,
      (tester) async {
        track.play();
        await wait(tester, 2);
        of('a').breakOff();
        await wait(tester, 1);
        expect(track.failed.single.name, 'a');
        expect((track.name, of('b').sounding), ('b', true));
      },
    );

    run(
      'one that breaks off leaves the others playing; alone, it stops',
      () => [voice('a', 40), voice('b', 40)],
      (tester) async {
        track.play();
        await wait(tester, 2);
        of('b').breakOff();
        await wait(tester, 1);
        expect(track.failed.single.name, 'b');
        expect(track.position, near(3));
        of('a').breakOff();
        await wait(tester, 1);
        expect(track.playing, isFalse);
        expect(track.position, near(3));
        // Play tries them again.
        track.play();
        await wait(tester, 1);
        expect((of('a').sounding, of('b').sounding), (true, true));
        expect(track.position, near(4));
      },
    );

    run(
      'the only one breaking off in the loop stops it, and Play tries again',
      () => [voice('a', 40)],
      (tester) async {
        track
          ..makeLoop(s(10), s(20))
          ..play();
        await wait(tester, 2);
        of('a').breakOff();
        await wait(tester, 1);
        expect((track.playing, track.failed.single.name), (false, 'a'));
        track.play();
        await wait(tester, 1);
        expect((track.playing, of('a').sounding), (true, true));
      },
    );

    run(
      'one after another, the loop goes round without the one that broke off',
      () => [voice('a', 6), voice('b', 10), voice('c', 10)],
      inOrder: true,
      (tester) async {
        track
          ..makeLoop(s(3), s(10))
          ..play();
        await wait(tester, 4);
        expect(of('b').sounding, isTrue);
        of('b').breakOff();
        await wait(tester, 1);
        expect((track.name, of('a').sounding), ('a', true));
        await wait(tester, 3);
        expect((track.name, of('a').sounding), ('a', true));
        expect(track.times, greaterThan(2));
        expect(of('c').seeks, isEmpty);
      },
    );

    run(
      'with the longer one missing, it stops when the other is over',
      () => [voice('a', 4), voice('b', 120)],
      gone: {'b'},
      (tester) async {
        track.play();
        await wait(tester, 5);
        expect(track.playing, isFalse);
        // Play starts over.
        track.play();
        await wait(tester, 1);
        expect(of('a').position, near(1));
        track.makeLoop(s(1), s(100));
        await wait(tester, 5);
        expect((track.playing, of('a').sounding), (true, true));
        // A loop with nothing to play in it stops.
        track
          ..makeLoop(s(50), s(100))
          ..seek(s(50));
        await wait(tester, 1);
        expect(track.playing, isFalse);
      },
    );

    run(
      'the longer one breaking off after the other, it stops there',
      () => [voice('a', 4), voice('b', 120), voice('take', 4, start: 30)],
      (tester) async {
        track.play();
        await wait(tester, 10);
        of('b').breakOff();
        await wait(tester, 1);
        // The recording is still to come.
        expect(track.playing, isTrue);
        await wait(tester, 21);
        expect(of('take').sounding, isTrue);
        await wait(tester, 5);
        expect(track.playing, isFalse);
        track
          ..setVoices([voice('a', 4), voice('b', 120)])
          ..play();
        await wait(tester, 10);
        of('b').breakOff();
        await wait(tester, 1);
        expect(track.playing, isFalse);
        expect(track.position, near(10));
      },
    );

    run(
      'one that loads slowly comes in in step',
      () => [voice('a', 40), voice('slow', 40)],
      held: {'slow'},
      (tester) async {
        track.play();
        await wait(tester, 3);
        final seeks = of('a').seeks.length;
        of('slow').held!.complete();
        await wait(tester, 1);
        expect(of('slow').sounding, isTrue);
        expect(
          of('slow').position,
          near(of('a').position.inMilliseconds / 1000),
        );
        expect(of('a').seeks, hasLength(seeks));
      },
    );

    run(
      'a recording made along with another begins where it did',
      () => [voice('a', 10), voice('take', 4, start: 3)],
      (tester) async {
        track.play();
        await wait(tester, 2);
        expect(of('take').playing, isFalse);
        await wait(tester, 3);
        expect(of('take').sounding, isTrue);
        expect(of('take').position, near(2));
        expect(track.position, near(5));
        // Alone it begins at once.
        track.setVoices([voice('take', 4, start: 3)]);
        expect(track.length, s(4));
      },
    );

    run(
      'ticked while playing, one joins in step; unticked, it leaves',
      () => [voice('a', 20), voice('b', 20)],
      (tester) async {
        track
          ..setVoices([voice('a', 20)])
          ..play();
        await wait(tester, 4);
        final seeks = of('a').seeks.length;
        players['b.mp3'] = FakePlayer(s(20));
        track.setVoices([voice('a', 20), voice('b', 20)]);
        await wait(tester, 2);
        expect(of('b').position, near(6));
        expect(of('b').sounding, isTrue);
        // The other played on.
        expect(of('a').seeks, hasLength(seeks));
        track.setVoices([voice('a', 20)]);
        await wait(tester, 1);
        expect(track.position, near(7));
        expect(track.playing, isTrue);
      },
    );

    run(
      'one that drifts is brought back in step',
      () => [voice('a', 30), voice('b', 20)],
      (tester) async {
        track.play();
        await wait(tester, 1);
        of('b').slip(of('b').position - s(1));
        await wait(tester, 2.5);
        expect(of('b').position, near(track.position.inMilliseconds / 1000));
        of('b').slip(of('b').position - s(0.1));
        await wait(tester, 5);
        final off = of('a').position - of('b').position;
        expect(off.inMilliseconds.abs(), lessThan(60));
        expect(of('b').rate, 1);
      },
    );

    run(
      'the loop rests between rounds and gets faster',
      () => [voice('a', 30), voice('b', 30)],
      (tester) async {
        track
          ..setSpeed(0.8)
          ..makeLoop(s(4), s(8))
          ..setRest(s(2))
          ..setRamp(0.1)
          ..seek(s(4))
          ..play();
        // Four seconds at 80% take five.
        await wait(tester, 5.3);
        expect(track.restLeft, greaterThan(Duration.zero));
        expect(track.position, s(4));
        expect((of('a').playing, of('b').playing), (false, false));
        await wait(tester, 2.2);
        expect((of('a').sounding, of('b').sounding), (true, true));
        expect(track.times, 2);
        expect(of('a').rate, closeTo(0.9, 1e-9));
        await wait(tester, 20);
        // Never past full speed.
        expect(of('b').rate, 1);
        track.clearLoop();
        await tester.pump(s(0.1));
        expect(of('a').rate, closeTo(0.8, 1e-9));
      },
    );

    run(
      'swapped for another in the rest, it starts once',
      () => [voice('a', 30)],
      (tester) async {
        track
          ..makeLoop(s(4), s(6))
          ..setRest(s(2))
          ..seek(s(4))
          ..play();
        await wait(tester, 2.5);
        expect(track.restLeft, greaterThan(Duration.zero));
        players['b.mp3'] = FakePlayer(s(30));
        track.setVoices([voice('b', 30)]);
        expect(track.restLeft, Duration.zero);
        await wait(tester, 3);
        expect(of('b').sounding, isTrue);
        expect(of('b').seeks, hasLength(1));
      },
    );

    testWidgets("a call or unplugging in the loop's rest pauses it", (
      tester,
    ) async {
      final player = FakePlayer(s(30));
      final system = StreamController<SystemPause>();
      addTearDown(system.close);
      final track =
          AudioTrack(testPlayer: (_) => player, testPauses: system.stream)
            ..setVoices([voice('a', 30)])
            ..makeLoop(s(4), s(6))
            ..setRest(s(2))
            ..seek(s(4))
            ..play();
      await wait(tester, 2.5);
      expect(track.restLeft, greaterThan(Duration.zero));
      system.add(SystemPause.begins);
      await wait(tester, 4);
      expect((track.playing, track.heldBySystem), (false, true));
      expect(player.playing, isFalse);
      system.add(SystemPause.ends);
      await wait(tester, 1);
      expect((track.playing, player.sounding), (true, true));

      await wait(tester, 1.5);
      expect(track.restLeft, greaterThan(Duration.zero));
      system.add(SystemPause.unplugged);
      await wait(tester, 4);
      system.add(SystemPause.ends);
      await wait(tester, 1);
      expect((track.playing, player.playing), (false, false));
      track.dispose();
      expect(system.hasListener, isFalse);
    });

    run('the loop ends on time', () => [voice('a', 30)], (tester) async {
      track
        ..makeLoop(s(4), s(6))
        ..play();
      var latest = Duration.zero;
      for (var i = 0; i < 400; i++) {
        await tester.pump(s(0.01));
        final at = of('a').position;
        if (at > latest) latest = at;
      }
      expect(track.times, greaterThan(1));
      expect(latest, near(6, 0.05));
    });

    run('each is as loud as it was set', () => [voice('a', 5), voice('b', 5)], (
      tester,
    ) async {
      track.setVoiceVolume('b', 0.3);
      await tester.pump();
      expect((of('a').loud, of('b').loud), (1, 0.3));
    });
  });
}
