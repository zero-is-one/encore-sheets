import 'dart:math' as math;
import 'dart:typed_data';

import 'package:encore_sheets/features/reader/practice/audio/note_gate.dart';
import 'package:encore_sheets/features/reader/practice/audio/pitch.dart';
import 'package:flutter_test/flutter_test.dart';

const _rate = 44100;
const _window = 4096;
const _step = _window / _rate;

/// A level in dB (0 is full scale) as an amplitude.
double _amp(double db) => math.pow(10, db / 20).toDouble();

/// Made-up sound, played to a [NoteGate] a window at a time.
class _Room {
  final gate = NoteGate();
  final _random = math.Random(7);
  int _at = 0;

  /// Plays [seconds] of noise at [noise] dB with the [notes] over it
  /// (their levels in dB, or a function of the time since the start of this
  /// call). Returns what the tuner read in each window.
  List<double?> play(
    double seconds, {
    double noise = -75,
    Map<double, double Function(double t)> notes = const {},
  }) {
    final read = <double?>[];
    final started = _at;
    while ((_at - started) / _rate < seconds) {
      final samples = Float64List(_window);
      for (var i = 0; i < _window; i++) {
        final t = _at++ / _rate;
        // Uniform noise of this level.
        var s = (_random.nextDouble() * 2 - 1) * math.sqrt(3) * _amp(noise);
        for (final MapEntry(key: hz, value: db) in notes.entries) {
          s += _amp(db(t - started / _rate)) * _voice(hz, t);
        }
        // As the microphone gives it: 16 bits.
        samples[i] = (s * 32768).round() / 32768;
      }
      read.add(gate.hear(PitchFrame(samples), _step));
    }
    return read;
  }

  /// A note with overtones; a low one's are stronger than its fundamental,
  /// as a small microphone hears a cello. Level 1 (0 dB).
  static double _voice(double hz, double t) {
    final parts = hz < 130
        ? const [0.4, 1.0, 0.8, 0.5, 0.3]
        : const [1.0, 0.5, 0.25];
    var sum = 0.0, power = 0.0;
    for (var h = 0; h < parts.length; h++) {
      sum += parts[h] * math.sin(2 * math.pi * hz * (h + 1) * t + h);
      power += parts[h] * parts[h] / 2;
    }
    return sum / math.sqrt(power);
  }
}

double Function(double) _at(double db) =>
    (_) => db;

double _power(double db) => math.pow(10, db / 10).toDouble();

/// A reading of [hz], within [cents].
Matcher _near(double hz, {required double cents}) =>
    closeTo(hz, hz * (math.pow(2, cents / 1200) - 1));

/// How often [read] goes between a note and nothing.
int _changes(List<double?> read) => [
  for (var i = 1; i < read.length; i++)
    if ((read[i] == null) != (read[i - 1] == null)) i,
].length;

const _notes = {'C2': 65.41, 'A4': 440.0, 'C7': 2093.0};

void main() {
  for (final MapEntry(key: name, value: hz) in _notes.entries) {
    group(name, () {
      test('a normal note in a quiet room is read at once', () {
        final room = _Room()..play(1);
        final read = room.play(2, notes: {hz: _at(-25)});
        expect(read, everyElement(_near(hz, cents: 1)));
      });

      test('a quiet note in a silent room is read', () {
        final room = _Room()..play(1, noise: -200);
        final read = room.play(2, noise: -200, notes: {hz: _at(-60)});
        expect(read.skip(1), everyElement(_near(hz, cents: 1)));
      });

      test('a note over steady noise is read, and steadily', () {
        final room = _Room()..play(2, noise: -45);
        final loud = room.play(2, noise: -45, notes: {hz: _at(-25)});
        expect(loud.skip(1), everyElement(_near(hz, cents: 3)));
        room.play(1, noise: -45);
        // Not far above it: one window later, and no gaps.
        final soft = room.play(5, noise: -45, notes: {hz: _at(-33)});
        expect(soft.skip(2), everyElement(_near(hz, cents: 15)));
      });

      test('a note held for 30 seconds is never learned as background', () {
        final room = _Room()..play(1, noise: -60);
        final read = room.play(30, noise: -60, notes: {hz: _at(-25)});
        expect(read, everyElement(_near(hz, cents: 2)));
        expect(room.gate.background, lessThan(_power(-59)));
        // So a softer note is heard as well as before.
        room.play(1, noise: -60);
        final soft = room.play(1, noise: -60, notes: {hz * 1.2: _at(-45)});
        expect(soft.skip(2), everyElement(_near(hz * 1.2, cents: 10)));
      });

      test('starting while already playing works, in noise too', () {
        for (final noise in [-75.0, -45.0]) {
          final room = _Room();
          final read = room.play(10, noise: noise, notes: {hz: _at(-25)});
          expect(read.skip(1), everyElement(_near(hz, cents: 4)));
        }
      });

      test('a note that fades out is read until it goes, then not again', () {
        final room = _Room()..play(1, noise: -60);
        final read = room.play(8, noise: -60, notes: {hz: (t) => -20 - 8 * t});
        expect(read.nonNulls, everyElement(_near(hz, cents: 20)));
        expect(_changes(read), 1);
        // Down to where it's lost in the noise.
        expect(read.nonNulls.length * _step, greaterThan(3.5));
        expect(read.last, isNull);
      });
    });
  }

  test('noise alone is never a note', () {
    final room = _Room();
    for (final noise in [-75.0, -55.0, -35.0, -15.0, -45.0]) {
      expect(room.play(5, noise: noise), everyElement(isNull));
    }
  });

  test('a room that gets louder is learned, and one that quiets too', () {
    final room = _Room()..play(3);
    expect(room.gate.background, closeTo(_power(-75), _power(-75)));
    expect(room.play(2, noise: -40), everyElement(isNull));
    expect(room.gate.background, greaterThan(_power(-42)));
    expect(room.play(1, noise: -40, notes: {440: _at(-34)}), [
      for (var i = 0; i < 11; i++) isNull,
    ]);
    final loud = room.play(1, noise: -40, notes: {440: _at(-20)});
    expect(loud.skip(1), everyElement(_near(440, cents: 5)));
    room.play(2);
    final soft = room.play(1, notes: {440: _at(-60)});
    expect(soft.skip(1), everyElement(_near(440, cents: 8)));
  });

  test('a room that gets louder under a held note', () {
    final room = _Room()..play(1);
    final read = [
      ...room.play(3, notes: {440: _at(-25)}),
      ...room.play(10, noise: -40, notes: {440: _at(-25)}),
    ];
    expect(read, everyElement(_near(440, cents: 5)));
    expect(room.play(5, noise: -40), everyElement(isNull));
  });

  test('a note wavering around the limit does not flicker', () {
    final room = _Room()..play(2, noise: -45);
    final read = room.play(
      20,
      noise: -45,
      notes: {440: (t) => -35.5 + 2 * math.sin(2 * math.pi * t)},
    );
    expect(read.nonNulls, everyElement(_near(440, cents: 15)));
    expect(_changes(read), lessThanOrEqualTo(1));
  });

  test('a run of notes in a quiet room is followed without a delay', () {
    final room = _Room()..play(1);
    for (final hz in [261.6, 293.7, 329.6, 349.2, 392.0, 440.0, 523.3]) {
      final read = room.play(4 * _step, notes: {hz: _at(-25)});
      expect(read, everyElement(_near(hz, cents: 1)));
    }
  });

  test('an octave down is followed at once', () {
    for (final hz in [1046.5, 440.0, 196.0]) {
      final room = _Room()..play(1);
      room.play(0.5, notes: {hz: _at(-25)});
      final read = room.play(0.5, notes: {hz / 2: _at(-25)});
      expect(read, everyElement(_near(hz / 2, cents: 1)));
    }
  });

  test('a breathy note in a quiet room is read', () {
    final room = _Room()..play(1);
    for (final hz in [587.3, 784.0]) {
      // The breath comes and goes with the note.
      final read = room.play(3, noise: -39, notes: {hz: _at(-30)});
      expect(read.skip(1), everyElement(_near(hz, cents: 10)));
      room.play(0.3);
    }
  });

  // The band: several players at once, each swelling and fading.
  Map<double, double Function(double)> band(double db) => {
    for (final (i, hz) in [196.0, 220.5, 293.0, 331.0, 441.5].indexed)
      hz: (t) => db + 6 * math.sin(t * (1.3 + i * 0.37) + i),
  };

  test('other players together are background', () {
    final room = _Room();
    expect(room.play(15, noise: -60, notes: band(-40)), everyElement(isNull));
    final read = room.play(5, noise: -60, notes: {...band(-40), 350: _at(-18)});
    expect(read.skip(2), everyElement(_near(350, cents: 10)));
    expect(room.play(10, noise: -60, notes: band(-40)), everyElement(isNull));
  });

  test('a far softer player does not take over in a short rest', () {
    final room = _Room()..play(1);
    room.play(2, notes: {440: _at(-15), 330: _at(-55)});
    expect(room.play(1, notes: {330: _at(-55)}), everyElement(isNull));
  });

  test('a rumble too low for a note is not one', () {
    final room = _Room()..play(1);
    final read = room.play(2, notes: {28: (t) => -30});
    expect(read.nonNulls.where((hz) => hz < 45), isEmpty);
  });
}
