// Plays Couperin's Les Barricades Mystérieuses on the app's own piano, a CC0 recording.
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:dart_melty_soundfont/dart_melty_soundfont.dart';
import 'package:flutter_test/flutter_test.dart';

const rate = 44100, beat = 12.5 / 30; // 12.5 frames: 144 BPM
void main() {
  test('piano', () {
    final synth = Synthesizer.loadByteData(
      ByteData.sublistView(File('assets/sounds/piano.sf2').readAsBytesSync()),
      SynthesizerSettings(
        sampleRate: rate,
        maximumPolyphony: 64,
        enableReverbAndChorus: false,
      ),
    );
    final ev = <(double, int, int)>[]; // time, key, velocity (0 = off)
    final r = Random(3);
    void note(int key, double at, double len, int vel) {
      final t = max(0.0, at * beat + (r.nextDouble() - .5) * .012);
      ev
        ..add((t, key, vel + r.nextInt(3)))
        ..add(((at + len) * beat, key, 0));
    }

    // Written by notes.mjs.
    final notes = jsonDecode(
      File('build/launch_video/notes.json').readAsStringSync(),
    ) as List;
    for (final n in notes.cast<List<Object?>>()) {
      note(
        n[0] as int,
        (n[1] as num).toDouble(),
        (n[2] as num).toDouble(),
        n[3] as int,
      );
    }
    ev.sort((a, b) => a.$1.compareTo(b.$1));
    final n = (rate * 700 / 30).round();
    final left = Float32List(n), right = Float32List(n);
    var at = 0;
    void to(int end) {
      end = min(end, n);
      if (end <= at) return;
      final a = Float32List(end - at), b = Float32List(end - at);
      synth.render(a, b);
      left.setAll(at, a);
      right.setAll(at, b);
      at = end;
    }

    for (final (t, key, vel) in ev) {
      to((t * rate).round());
      vel == 0
          ? synth.noteOff(channel: 0, key: key)
          : synth.noteOn(channel: 0, key: key, velocity: vel);
    }
    to(n);
    final out = Float32List(n * 2);
    for (var i = 0; i < n; i++) {
      out[i * 2] = left[i];
      out[i * 2 + 1] = right[i];
    }
    File('build/launch_video/piano.f32')
        .writeAsBytesSync(out.buffer.asUint8List());
  });
}
