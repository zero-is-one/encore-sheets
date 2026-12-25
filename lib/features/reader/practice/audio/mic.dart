import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:record/record.dart';

import '../../../../core/audio/audio_engine.dart';
import '../../../../core/audio/ios_session.dart';
import 'note_gate.dart';
import 'one_at_a_time.dart';
import 'pitch.dart';

/// What the tuner and the recorder share: how they take the system's
/// interruptions, and following whether the microphone is still heard.
mixin Mic {
  /// A pause that lasts longer isn't the system changing microphones.
  static const goesOnWithin = Duration(seconds: 3);

  /// Another app's sound changes nothing, except on iPad, where a call
  /// takes the microphone away: only a mode that pauses tells of it.
  static final interruption = Platform.isIOS
      ? AudioInterruptionMode.pauseResume
      : AudioInterruptionMode.none;

  /// Told when the recorder pauses, goes on or ends by itself.
  void Function(RecordState state)? onState;
  StreamSubscription<RecordState>? _states;

  /// Follows [states] until [unwatch].
  @visibleForTesting
  void watch(Stream<RecordState> states) {
    unwatch();
    _states = states.listen(
      (state) => onState?.call(state),
      // One that ends the recording comes with a stop too.
      onError: (Object e) => debugPrint('Microphone: $e'),
    );
  }

  /// Before stopping: that stop is asked for.
  @visibleForTesting
  void unwatch() {
    unawaited(_states?.cancel());
    _states = null;
  }
}

/// The tuner's ear: streams the microphone and reports the pitch heard
/// (Hz, or null when no note stands out from the room, see [NoteGate])
/// about ten times a second.
class PitchListener with Mic {
  PitchListener({@visibleForTesting AudioRecorder? recorder}) : _rec = recorder;

  AudioRecorder? _rec;
  StreamSubscription<Uint8List>? _sub;
  final _buffer = <double>[];
  final _turns = OneAtATime();

  static const _window = 4096;
  static const _rate = 44100;

  bool get listening => _sub != null;

  /// Starts listening. False if the microphone can't be used (no
  /// permission, no plugin).
  Future<bool> start(void Function(double? hz) onPitch) =>
      _turns.run(() => _start(onPitch));

  Future<bool> _start(void Function(double? hz) onPitch) async {
    if (listening) return true;
    if (!AudioEngine.available && _rec == null) return false;
    try {
      final rec = _rec ??= AudioRecorder();
      if (!await rec.hasPermission()) return false;
      await prepareIosSession();
      final stream = await rec.startStream(
        RecordConfig(
          audioInterruption: Mic.interruption,
          audioRouteChange: AudioRouteChangeMode.follow,
          encoder: AudioEncoder.pcm16bits,
          sampleRate: _rate,
          numChannels: 1,
          // Automatic gain and noise suppression would fight with the
          // gate. They're off by default here, but Android's default
          // source may add the maker's own; this one is meant not to.
          androidConfig: const AndroidRecordConfig(
            audioSource: AndroidAudioSource.voiceRecognition,
          ),
        ),
      );
      watch(rec.onStateChanged());
      // A new one each time: the room may have changed since.
      final gate = NoteGate();
      _sub = stream.listen((bytes) {
        _buffer.addAll(pcm16(bytes));
        if (_buffer.length < _window) return;
        final window = Float64List.fromList(
          _buffer.sublist(_buffer.length - _window),
        );
        final seconds = _buffer.length / _rate;
        _buffer.clear();
        onPitch(gate.hear(PitchFrame(window), seconds));
      });
      return true;
    } on Object catch (e) {
      debugPrint('Tuner microphone: $e');
      return false;
    }
  }

  /// Stops listening, once started if it still is starting.
  Future<void> stop() => _turns.run(_stop);

  Future<void> _stop() async {
    unwatch();
    await _sub?.cancel();
    _sub = null;
    _buffer.clear();
    try {
      await _rec?.stop();
    } on Object {
      // Not recording.
    }
  }

  Future<void> dispose() => _turns.run(() async {
    await _stop();
    await _rec?.dispose();
    _rec = null;
  });
}

/// Records takes to files.
class TakeRecorder with Mic {
  TakeRecorder({@visibleForTesting AudioRecorder? recorder}) : _rec = recorder;

  AudioRecorder? _rec;
  final _turns = OneAtATime();

  /// Starts recording to [path] (AAC in an .m4a). False when the
  /// microphone can't be used.
  Future<bool> start(String path) => _turns.run(() => _start(path));

  Future<bool> _start(String path) async {
    if (!AudioEngine.available && _rec == null) return false;
    try {
      final rec = _rec ??= AudioRecorder();
      if (!await rec.hasPermission()) return false;
      await prepareIosSession();
      await rec.start(
        RecordConfig(
          audioInterruption: Mic.interruption,
          audioRouteChange: AudioRouteChangeMode.follow,
        ),
        path: path,
      );
      watch(rec.onStateChanged());
      return true;
    } on Object catch (e) {
      debugPrint('Recorder: $e');
      return false;
    }
  }

  /// Stops (once started, if it still is starting); the file's path, or
  /// null.
  Future<String?> stop() => _turns.run(() async {
    unwatch();
    try {
      return await _rec?.stop();
    } on Object {
      return null;
    }
  });

  Future<void> dispose() => _turns.run(() async {
    unwatch();
    await _rec?.dispose();
    _rec = null;
  });
}
