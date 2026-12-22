import 'dart:async';
import 'dart:isolate';

import 'package:dart_melty_soundfont/dart_melty_soundfont.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'wav.dart';

/// The piano's SoundFont (FreePats Upright Piano KW, CC0).
const pianoSoundFont = 'assets/sounds/piano.sf2';

/// How long a rendered note lasts: low strings ring longer.
double pianoNoteSeconds(int midi) => midi < 48
    ? 5
    : midi < 72
    ? 3.5
    : 2.5;

/// Plays [midi] on the SoundFont [synth] (a MIDI note-on) and records it
/// as a WAV, held for [pianoNoteSeconds] and faded out at the very end.
Uint8List renderPianoNote(Synthesizer synth, int midi, {int velocity = 96}) {
  synth
    ..reset()
    ..noteOn(channel: 0, key: midi, velocity: velocity);
  final n = (sampleRate * pianoNoteSeconds(midi)).round();
  final left = Float32List(n);
  final right = Float32List(n);
  synth.render(left, right);
  final mono = Float64List(n);
  final fade = (sampleRate * 0.08).round();
  for (var i = 0; i < n; i++) {
    final tail = n - i;
    final env = tail < fade ? tail / fade : 1.0;
    mono[i] = (left[i] + right[i]) * env;
  }
  return wav(mono);
}

/// The SoundFont synthesizer set up for one dry piano voice.
Synthesizer pianoSynth(ByteData soundFont) => Synthesizer.loadByteData(
  soundFont,
  SynthesizerSettings(
    sampleRate: sampleRate,
    maximumPolyphony: 8,
    enableReverbAndChorus: false,
  ),
);

/// Renders piano notes from the SoundFont on a background isolate, one at
/// a time, in the order last asked for, and hands each one to [onNote].
class PianoSampler {
  PianoSampler({required this.onNote});

  /// A note is rendered: [wav] is its sound.
  final void Function(int midi, Uint8List wav) onNote;

  final _queue = <int>[];
  final _asked = <int>{};
  SendPort? _worker;
  ReceivePort? _inbox;
  Isolate? _isolate;
  Future<void>? _starting;
  bool _busy = false;

  /// Loads the SoundFont and starts the worker (once).
  Future<void> start() => _starting ??= _start();

  Future<void> _start() async {
    final data = await rootBundle.load(pianoSoundFont);
    final inbox = _inbox = ReceivePort();
    inbox.listen(_received);
    _isolate = await Isolate.spawn(_work, (
      inbox.sendPort,
      TransferableTypedData.fromList([data.buffer.asUint8List()]),
    ), debugName: 'piano sampler');
  }

  /// Renders [midis] next, first to last, skipping notes already done.
  /// Replaces what was still waiting.
  void want(Iterable<int> midis) {
    _queue
      ..clear()
      ..addAll(midis.where((m) => !_asked.contains(m)));
    _next();
  }

  /// Renders [midi], a key just pressed, before what else is waiting.
  void wantNow(int midi) {
    if (_asked.contains(midi)) return;
    _queue
      ..remove(midi)
      ..insert(0, midi);
    _next();
  }

  /// The notes still to be rendered, next first.
  @visibleForTesting
  List<int> get waiting => List.unmodifiable(_queue);

  void _received(Object? message) {
    switch (message) {
      case final SendPort port:
        _worker = port;
      case (final int midi, final TransferableTypedData bytes):
        _busy = false;
        onNote(midi, bytes.materialize().asUint8List());
    }
    _next();
  }

  void _next() {
    final worker = _worker;
    if (_busy || worker == null || _queue.isEmpty) return;
    final midi = _queue.removeAt(0);
    _asked.add(midi);
    _busy = true;
    worker.send(midi);
  }

  void dispose() {
    _isolate?.kill(priority: Isolate.immediate);
    _inbox?.close();
  }
}

void _work((SendPort, TransferableTypedData) args) {
  final (out, bytes) = args;
  final synth = pianoSynth(
    ByteData.sublistView(bytes.materialize().asUint8List()),
  );
  final inbox = ReceivePort();
  out.send(inbox.sendPort);
  inbox.listen((m) {
    final midi = m! as int;
    out.send((
      midi,
      TransferableTypedData.fromList([renderPianoNote(synth, midi)]),
    ));
  });
}

/// The keys from [low] to [high], the middle ones first, then the
/// [margin] keys beyond each end, nearest first.
List<int> pianoWarmOrder(int low, int high, {int margin = 12}) {
  final mid = (low + high) / 2;
  int byMiddle(int a, int b) => (a - mid).abs().compareTo((b - mid).abs());
  final inView = [for (var m = low; m <= high; m++) m]..sort(byMiddle);
  final around = [
    for (var d = 1; d <= margin; d++) ...[low - d, high + d],
  ];
  return [...inView, ...around].where((m) => m >= 21 && m <= 108).toList();
}
