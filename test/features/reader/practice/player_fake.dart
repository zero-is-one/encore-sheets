import 'dart:async';

import 'package:clock/clock.dart';
import 'package:encore_sheets/core/audio/file_player.dart';

/// A player that does what it's told at once, and goes on with the (test's)
/// time.
class FakePlayer implements FilePlayer {
  FakePlayer(this.length);

  @override
  Duration length;
  final _changes = StreamController<void>.broadcast();
  final seeks = <Duration>[];

  /// Its file isn't there.
  bool gone = false;

  /// Loading waits for this.
  Completer<void>? held;

  double rate = 1;
  double loud = 1;
  double pitch = 1;
  Duration _at = Duration.zero;
  DateTime _since = clock.now();
  bool _playing = false;

  /// The file turns out to be [to] long as it's opened.
  void measured(Duration to) {
    length = to;
    _changes.add(null);
  }

  /// Moves it to [at] without anyone asking: drift.
  void slip(Duration at) {
    _at = at;
    _since = clock.now();
  }

  /// The system pauses it, or plays it on.
  void system({required bool plays}) {
    slip(position);
    _playing = plays;
    _changes.add(null);
  }

  /// The rest of its file can't be read: it stands still.
  void breakOff() {
    slip(position);
    broken = true;
    _changes.add(null);
  }

  void complete() {
    slip(length);
    _changes.add(null);
  }

  @override
  bool broken = false;

  @override
  bool get playing => _playing;

  /// Heard right now.
  bool get sounding => playing && !broken && position < length;

  @override
  Duration get position {
    final at = _playing && !broken
        ? _at + clock.now().difference(_since) * rate
        : _at;
    return at > length ? length : at;
  }

  @override
  bool get completed => !broken && position >= length;

  @override
  Stream<void> get changes => _changes.stream;

  @override
  Future<Duration> load(String path, {Duration? known}) async {
    await held?.future;
    broken = false;
    if (gone) throw Exception('no file');
    return length;
  }

  @override
  void seek(Duration to) {
    seeks.add(to);
    slip(to);
  }

  @override
  void play() {
    slip(position);
    _playing = true;
  }

  @override
  void pause() {
    slip(position);
    _playing = false;
  }

  @override
  void setSpeed(double speed) {
    slip(position);
    rate = speed;
  }

  @override
  void setVolume(double volume) => loud = volume;
  @override
  void setPitch(double to) => pitch = to;
  @override
  Future<void> dispose() async {}
}
