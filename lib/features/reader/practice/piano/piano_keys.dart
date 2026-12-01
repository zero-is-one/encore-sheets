import 'dart:math' as math;
import 'dart:ui';

/// The 88 keys of a piano, A0 to C8, as MIDI note numbers, and where each
/// sits on the keyboard counted in white keys from A0.
abstract final class PianoKeys {
  static const lowest = 21; // A0
  static const highest = 108; // C8
  static const whiteCount = 52;

  /// White keys below each pitch class within an octave (C = 0).
  static const _whitesBelowInOctave = [0, 1, 1, 2, 2, 3, 4, 4, 5, 5, 6, 6];

  /// Pitch class of each white key within an octave.
  static const _whiteSteps = [0, 2, 4, 5, 7, 9, 11];
  static const _names = [
    'C', 'C#', 'D', 'D#', 'E', 'F', 'F#', 'G', 'G#', 'A', 'A#', 'B', //
  ];

  static bool isBlack(int midi) => const {1, 3, 6, 8, 10}.contains(midi % 12);

  static int _whitesBelow(int midi) =>
      7 * (midi ~/ 12) + _whitesBelowInOctave[midi % 12];

  /// White keys between A0 and [midi]: a white key's index, or for a black
  /// key the index of the white key just above it (the black key sits on
  /// that key's left edge).
  static int whiteIndex(int midi) => _whitesBelow(midi) - _whitesBelow(lowest);

  /// The MIDI note of white key [index] (0 = A0).
  static int whiteMidi(int index) {
    final n = index + _whitesBelow(lowest);
    return 12 * (n ~/ 7) + _whiteSteps[n % 7];
  }

  /// "C4", "F#3": the name of [midi], with C4 as middle C (60).
  static String name(int midi) => '${_names[midi % 12]}${midi ~/ 12 - 1}';

  /// Frequency of [midi] in equal temperament with A4 at [a4] Hz.
  static double hz(int midi, {double a4 = 440}) =>
      a4 * math.pow(2, (midi - 69) / 12).toDouble();
}

/// Where the keys are drawn, for painting and finding the key under a
/// finger. [first] is the white key (from A0, fractional while sliding) at
/// the left edge; [keyWidth] is a white key's width; touches below
/// [blackDepth] only reach white keys.
class PianoLayout {
  const PianoLayout({
    required this.keyWidth,
    required this.height,
    required this.blackDepth,
    required this.first,
  });

  final double keyWidth;
  final double height;
  final double blackDepth;
  final double first;

  /// A black key's width, in white keys.
  static const blackWidth = 0.6;

  /// Left edge of white key [index].
  double whiteLeft(int index) => (index - first) * keyWidth;

  /// The key's outline, from the top; a white key runs the full [height].
  Rect keyRect(int midi) {
    final left = whiteLeft(PianoKeys.whiteIndex(midi));
    if (!PianoKeys.isBlack(midi)) {
      return Rect.fromLTWH(left, 0, keyWidth, height);
    }
    final w = keyWidth * blackWidth;
    return Rect.fromLTWH(left - w / 2, 0, w, blackDepth);
  }

  /// The key under [p] (local to the keyboard), or null off the keys.
  int? keyAt(Offset p) {
    if (p.dy < 0 || p.dy > height) return null;
    final x = p.dx / keyWidth + first;
    if (p.dy < blackDepth) {
      final edge = x.round();
      if ((x - edge).abs() < blackWidth / 2 &&
          edge > 0 &&
          edge < PianoKeys.whiteCount) {
        final black = PianoKeys.whiteMidi(edge) - 1;
        if (PianoKeys.isBlack(black)) return black;
      }
    }
    final i = x.floor();
    if (i < 0 || i >= PianoKeys.whiteCount) return null;
    return PianoKeys.whiteMidi(i);
  }

  /// The [first] key that keeps a keyboard [visible] white keys wide on
  /// the piano.
  static double clampFirst(double first, double visible) =>
      first.clamp(0, math.max(0, PianoKeys.whiteCount - visible)).toDouble();
}
