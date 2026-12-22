import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../core/theme/encore_colors.dart';
import 'metronome.dart';

/// A dot that blinks on each beat of [metronome], a size bigger on the
/// downbeat. Build it again as the metronome changes.
class BeatDot extends StatelessWidget {
  const BeatDot({required this.metronome, required this.size, super.key});

  final Metronome metronome;
  final double size;

  @override
  Widget build(BuildContext context) {
    final m = metronome;
    // Fade within the beat, never longer than 300 ms.
    final fade = math.min(300, 60000 ~/ m.bpm * 0.8).round();
    final d = m.beat == 0 ? size + 1 : size;
    return TweenAnimationBuilder<double>(
      // A new key per beat restarts the blink.
      key: ValueKey(m.beatsCounted),
      tween: Tween(begin: 1, end: 0.25),
      duration: Duration(milliseconds: fade),
      builder: (context, t, _) => Container(
        width: d,
        height: d,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: EncoreColors.amber.withValues(alpha: t),
        ),
      ),
    );
  }
}
