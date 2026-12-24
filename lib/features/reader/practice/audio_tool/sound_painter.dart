import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/encore_colors.dart';
import '../audio/wave_shapes.dart';
import '../audio_voice.dart';

/// A stretch of the player's time line.
typedef TimeSpan = ({Duration from, Duration to});

/// Draws how loud the audio is along the [view], one line every few pixels:
/// amber within the [loop]. Audio playing together is drawn as one. Nothing
/// where the sound couldn't be read.
class SoundPainter extends CustomPainter {
  SoundPainter({
    required this.steps,
    required this.view,
    required this.loop,
    required WaveShape? Function(AudioVoice v) shapeOf,
  }) : _volumes = [
         for (final s in steps)
           for (final v in s.voices) v.volume,
       ],
       _shapes = [
         for (final s in steps)
           for (final v in s.voices) shapeOf(v),
       ];

  final List<AudioStep> steps;
  final TimeSpan view;
  final TimeSpan? loop;

  /// Of each voice of each step, in turn.
  final List<double> _volumes;
  final List<WaveShape?> _shapes;

  static const _gap = 3.0;

  @override
  void paint(Canvas canvas, Size size) {
    final length = (view.to - view.from).inMicroseconds;
    if (length <= 0) return;
    Paint pen(Color color) => Paint()
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round
      ..color = color;
    final plain = pen(EncoreColors.textMuted);
    final looped = pen(EncoreColors.amber);
    final middle = size.height / 2;
    Duration at(double x) =>
        view.from + Duration(microseconds: (length * x / size.width).round());
    for (var x = _gap / 2; x < size.width; x += _gap) {
      final (from, to) = (at(x - _gap / 2), at(x + _gap / 2));
      final loud = _loudest(from, to);
      if (loud == null) continue;
      final tall = math.max(1.0, loud * (size.height - 10));
      final l = loop;
      final within = l != null && to > l.from && from < l.to;
      canvas.drawLine(
        Offset(x, middle - tall / 2),
        Offset(x, middle + tall / 2),
        within ? looped : plain,
      );
    }
  }

  /// The loudest anything is from [from] to [to], 0–1, or null when that
  /// isn't known.
  double? _loudest(Duration from, Duration to) {
    double? loudest;
    var n = -1;
    for (final s in steps) {
      for (final v in s.voices) {
        n++;
        final shape = _shapes[n];
        if (shape == null || to <= s.at || from >= s.end) continue;
        int index(Duration t) =>
            s.within(v, t).inMilliseconds * WaveShapes.perSecond ~/ 1000;
        final first = math.max(0, index(from));
        final last = math.min(shape.length, math.max(index(to), first + 1));
        for (var i = first; i < last; i++) {
          loudest = math.max(loudest ?? 0, shape[i] / 255 * v.volume);
        }
      }
    }
    return loudest;
  }

  @override
  bool shouldRepaint(SoundPainter old) =>
      !identical(old.steps, steps) ||
      old.view != view ||
      old.loop != loop ||
      !listEquals(old._volumes, _volumes) ||
      !listEquals(old._shapes, _shapes);
}
