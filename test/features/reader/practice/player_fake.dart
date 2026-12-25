import 'dart:async';

import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:just_audio/just_audio.dart';

/// A player that does what it's told at once, says so a moment later, and
/// goes on with the (test's) time.
class FakePlayer extends Fake implements AudioPlayer {
  FakePlayer(this.length);

  final Duration length;
  final _states = StreamController<PlayerState>.broadcast();
  final seeks = <Duration>[];

  /// Its file isn't there.
  bool gone = false;

  /// Loads without saying how long it is (as on Windows): [say] does.
  bool unsaid = false;
  final _said = Completer<Duration?>();
  void say() => _said.complete(length);

  /// Loading waits for this.
  Completer<void>? held;

  double rate = 1;
  double loud = 1;
  Duration _at = Duration.zero;
  DateTime _since = clock.now();
  bool _playing = false;

  void _report(ProcessingState s) => _states.add(PlayerState(_playing, s));

  /// Moves it to [at] without anyone asking: drift.
  void slip(Duration at) {
    _at = at;
    _since = clock.now();
  }

  /// The system pauses it, or plays it on.
  void system({required bool plays}) {
    slip(position);
    _playing = plays;
    _report(ProcessingState.ready);
  }

  /// The rest of its file can't be read: it stands still.
  void breakOff() {
    slip(position);
    broken = true;
    _report(ProcessingState.idle);
  }

  bool broken = false;

  void complete() {
    slip(length);
    _report(ProcessingState.completed);
  }

  @override
  bool get playing => _playing;

  /// Heard right now.
  bool get sounding => playing && position < length;

  @override
  Duration get position {
    final at = _playing && !broken
        ? _at + clock.now().difference(_since) * rate
        : _at;
    return at > length ? length : at;
  }

  @override
  ProcessingState get processingState => broken
      ? ProcessingState.idle
      : position >= length
      ? ProcessingState.completed
      : ProcessingState.ready;

  @override
  Stream<PlayerState> get playerStateStream => _states.stream;

  @override
  Future<Duration?> setFilePath(
    String filePath, {
    Duration? initialPosition,
    bool preload = true,
    dynamic tag,
  }) async {
    await held?.future;
    broken = false;
    if (gone) throw Exception('no file');
    return unsaid ? null : length;
  }

  @override
  Duration? get duration => _said.isCompleted ? length : null;
  @override
  Stream<Duration?> get durationStream => _said.future.asStream();

  @override
  Future<void> seek(Duration? position, {int? index}) async {
    seeks.add(position!);
    slip(position);
    _report(ProcessingState.buffering);
    await Future<void>.delayed(Duration.zero);
    _report(ProcessingState.ready);
  }

  @override
  Future<void> play() async {
    slip(position);
    _playing = true;
    _report(ProcessingState.ready);
  }

  @override
  Future<void> pause() async {
    if (!_playing) return;
    slip(position);
    _playing = false;
    _report(ProcessingState.ready);
  }

  @override
  Future<void> setSpeed(double speed) async {
    slip(position);
    rate = speed;
  }

  @override
  Future<void> setVolume(double volume) async => loud = volume;
  @override
  Future<void> setPitch(double pitch) async {}
}
