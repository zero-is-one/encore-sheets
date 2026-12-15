import 'dart:math' as math;

import 'pitch.dart';

/// Decides which sounds the tuner reads as notes, fitting itself to the
/// room: it keeps an estimate of the background ([background]) and lets
/// through notes that stand out from it, so soft notes count in a quiet
/// room and a noisy room's murmur doesn't.
///
/// The background is learned from sound with no clear pitch. A note being
/// read never raises it, however long it's held: only what's left of the
/// sound without the note counts, and only to lower it.
///
/// A note takes more to start than to go on, so one near the limit doesn't
/// come and go.
class NoteGate {
  /// The softest note read in a silent room (−65 dB), and the softest one
  /// already being read may fade to (−70 dB).
  static const quietest = 3e-7, quietestHeld = 1e-7;

  /// How far above the background a note must be to start (10 dB), and to
  /// go on (4 dB).
  static const margin = 10.0, marginHeld = 2.5;

  /// How much of the sound may be something other than the note, for it to
  /// start and to go on.
  static const unclear = 0.15, unclearHeld = 0.25;

  /// How much less clear than a lower pitch the note being read may be and
  /// still be taken for it.
  static const octaveSlack = 0.1;

  /// A note this far above the background (20 dB) is read at once. One
  /// nearer to it must be heard twice running.
  static const clearMargin = 100.0;

  /// A note with more than [wandering] of other sound in it moves only
  /// [steadying] of the way to each new reading, as noise makes those
  /// wander.
  static const wandering = 0.05, steadying = 0.4;

  /// A different note this far below the last one (30 dB) is taken for
  /// someone else's. The last note's level is forgotten at 6 dB a second.
  static const belowLast = 1e-3, forgetPerSecond = 0.25;

  /// Seconds of sound the background is judged from, how much of it must be
  /// heard before notes are read at once, and how long a note being read
  /// may drop out and still go on.
  static const memory = 2.0, settling = 0.3, dropout = 0.35;

  /// Recent background levels, oldest first.
  final _room = <({double power, double seconds})>[];

  double _elapsed = 0;

  /// The note being read, and for how long it hasn't been heard.
  double? _held;
  double _missing = 0;

  /// A different note heard once, waiting to be heard again.
  double? _waiting;

  /// The level of the last note read, fading.
  double _last = 0;

  /// The background's level (mean square): the lower third of what was
  /// heard lately, so bangs and the moments between notes don't count.
  double get background {
    if (_room.isEmpty) return 0;
    final levels = [for (final r in _room) r.power]..sort();
    return levels[levels.length ~/ 3];
  }

  /// Hears [frame], [seconds] after the one before. The pitch in Hz of the
  /// note it holds, or null when no note stands out.
  double? hear(PitchFrame frame, double seconds) {
    final settled = _elapsed >= settling;
    _elapsed += seconds;
    _last *= math.pow(forgetPerSecond, seconds);
    final room = background;

    final found = frame.pitch(unclear);
    final held = _held;
    if (held != null) {
      final on = _goingOn(frame, held, found);
      if (on != null &&
          _level(frame, on) >= math.max(quietestHeld, room * marginHeld)) {
        return _read(frame, on, seconds);
      }
    }

    _missing += seconds;
    if (_missing > dropout) _held = null;

    if (found == null) {
      _waiting = null;
      _learn(frame.power * frame.noisiness, seconds);
      return null;
    }
    final level = _level(frame, found);
    if (level < math.max(quietest, room * margin) ||
        level < _last * belowLast) {
      _waiting = null;
      return null;
    }
    final waiting = _waiting;
    final again = waiting != null && _same(found.hz, waiting);
    if (again || (settled && level >= room * clearMargin)) {
      return _read(frame, found, seconds);
    }
    _waiting = found.hz;
    return null;
  }

  /// The note being read, at [held] Hz, if it's still in [frame], where
  /// the clearest pitch is [found]. It may go on where it's no longer clear
  /// enough to start.
  static Pitch? _goingOn(PitchFrame frame, double held, Pitch? found) {
    if (found != null && _same(found.hz, held)) return found;
    // A higher note than before is a new one.
    if (found != null && found.hz > held) return null;
    final faint = frame.pitchNear(held, unclearHeld);
    if (faint == null || found == null) return faint;
    // A sound repeats at twice the delay as well, so a note that's a little
    // unclear can look like one an octave lower.
    return faint.unclear < found.unclear + octaveSlack ? faint : null;
  }

  double _read(PitchFrame frame, Pitch note, double seconds) {
    final held = _held;
    final hz = held != null && note.unclear > wandering && _same(note.hz, held)
        ? held + (note.hz - held) * steadying
        : note.hz;
    _held = hz;
    _missing = 0;
    _waiting = null;
    _last = math.max(_last, _level(frame, note));
    // What isn't the note is the room, and the player's own breath or bow.
    final rest = frame.power * note.unclear;
    if (_room.isNotEmpty) _learn(math.min(rest, background), seconds);
    return hz;
  }

  void _learn(double power, double seconds) {
    _room.add((power: power, seconds: seconds));
    var total = 0.0;
    for (final r in _room) {
      total += r.seconds;
    }
    while (total > memory && _room.length > 1) {
      total -= _room.removeAt(0).seconds;
    }
  }

  /// How loud [note] is within [frame].
  static double _level(PitchFrame frame, Pitch note) =>
      frame.power * (1 - math.min(1, note.unclear));

  static bool _same(double a, double b) => a < b * semitone && b < a * semitone;
}
