import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:record/record.dart';

import 'pitch.dart';
import 'sound.dart';

/// The tuner's ear: streams the microphone and reports the pitch heard
/// (Hz, or null for silence) about ten times a second.
class PitchListener {
  AudioRecorder? _rec;
  StreamSubscription<Uint8List>? _sub;
  final _buffer = <double>[];

  static const _window = 4096;

  bool get listening => _sub != null;

  /// Starts listening. False if the microphone can't be used (no
  /// permission, no plugin).
  Future<bool> start(void Function(double? hz) onPitch) async {
    if (!Sound.available || listening) return listening;
    try {
      final rec = _rec ??= AudioRecorder();
      if (!await rec.hasPermission()) return false;
      final stream = await rec.startStream(
        const RecordConfig(
          encoder: AudioEncoder.pcm16bits,
          sampleRate: 44100,
          numChannels: 1,
        ),
      );
      _sub = stream.listen((bytes) {
        _buffer.addAll(pcm16(bytes));
        if (_buffer.length < _window) return;
        final window = Float64List.fromList(
          _buffer.sublist(_buffer.length - _window),
        );
        _buffer.clear();
        onPitch(detectPitch(window));
      });
      return true;
    } on Object catch (e) {
      debugPrint('Tuner microphone: $e');
      return false;
    }
  }

  Future<void> stop() async {
    await _sub?.cancel();
    _sub = null;
    _buffer.clear();
    try {
      await _rec?.stop();
    } on Object {
      // Not recording.
    }
  }

  Future<void> dispose() async {
    await stop();
    await _rec?.dispose();
    _rec = null;
  }
}

/// Records takes to files.
class TakeRecorder {
  AudioRecorder? _rec;

  /// Starts recording to [path] (AAC in an .m4a). False when the
  /// microphone can't be used.
  Future<bool> start(String path) async {
    if (!Sound.available) return false;
    try {
      final rec = _rec ??= AudioRecorder();
      if (!await rec.hasPermission()) return false;
      await rec.start(const RecordConfig(), path: path);
      return true;
    } on Object catch (e) {
      debugPrint('Recorder: $e');
      return false;
    }
  }

  /// Stops; the file's path, or null.
  Future<String?> stop() async {
    try {
      return await _rec?.stop();
    } on Object {
      return null;
    }
  }

  Future<void> dispose() async {
    await _rec?.dispose();
    _rec = null;
  }
}
