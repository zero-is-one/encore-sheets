import 'dart:async';

import 'package:encore_sheets/features/reader/practice/practice_tools.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:just_audio/just_audio.dart';

/// A player that does what it's told at once, and says so a moment later.
class _Player extends Fake implements AudioPlayer {
  final _states = StreamController<PlayerState>.broadcast();
  final _positions = StreamController<Duration>.broadcast();
  final seeks = <Duration>[];

  @override
  bool playing = false;

  void _report(ProcessingState s) => _states.add(PlayerState(playing, s));

  /// The system pauses it, or plays it on.
  void system({required bool plays}) {
    playing = plays;
    _report(ProcessingState.ready);
  }

  void reach(Duration at) => _positions.add(at);
  void complete() => _report(ProcessingState.completed);

  @override
  Stream<PlayerState> get playerStateStream => _states.stream;
  @override
  Stream<Duration> get positionStream => _positions.stream;

  @override
  Future<Duration?> setFilePath(
    String filePath, {
    Duration? initialPosition,
    bool preload = true,
    dynamic tag,
  }) async => const Duration(minutes: 1);

  @override
  Future<void> seek(Duration? position, {int? index}) async {
    seeks.add(position!);
    _report(ProcessingState.buffering);
    await Future<void>.delayed(Duration.zero);
    _report(ProcessingState.ready);
  }

  @override
  Future<void> play() async {
    playing = true;
    _report(ProcessingState.ready);
  }

  @override
  Future<void> pause() async {
    if (!playing) return;
    playing = false;
    _report(ProcessingState.ready);
  }

  @override
  Future<void> setSpeed(double speed) async {}
  @override
  Future<void> setVolume(double volume) async {}
  @override
  Future<void> setPitch(double pitch) async {}
}

void main() {
  late _Player player;
  late AudioTrack track;

  setUp(() async {
    player = _Player();
    track = AudioTrack(sample: false, testPlayer: player);
    addTearDown(track.dispose);
    await track.load(
      file: 'track.mp3',
      title: 'Track',
      length: const Duration(minutes: 1),
    );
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

  test('paused by the user during a call, it stays paused after it', () async {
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
    player
      ..reach(const Duration(seconds: 59, milliseconds: 800))
      ..complete();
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
      ..setLoopStart(const Duration(seconds: 30))
      ..setLoopEnd(const Duration(minutes: 1))
      ..play();
    await pumpEventQueue();
    player.complete();
    await pumpEventQueue();
    expect(player.seeks.last, const Duration(seconds: 30));
    expect((track.playing, player.playing), (true, true));
  });
}
