import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../core/theme/encore_colors.dart';
import 'metronome.dart';

/// Border around the score that flashes on each beat while the metronome
/// runs in Visible or Both mode (stronger on the downbeat), so you can keep
/// time while seeing the whole page. Lets touches through.
class VisiblePulse extends StatelessWidget {
  const VisiblePulse({required this.metronome, super.key});

  final Metronome metronome;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: ListenableBuilder(
        listenable: metronome,
        builder: (context, _) {
          final m = metronome;
          if (!m.running || !m.mode.showsPulse) return const SizedBox.expand();
          final downbeat = m.beat == 0;
          // Fade within the beat, never longer than 300 ms.
          final fade = math.min(300, 60000 ~/ m.bpm * 0.8).round();
          return TweenAnimationBuilder<double>(
            // A new key per beat restarts the flash.
            key: ValueKey(m.beatsCounted),
            tween: Tween(begin: 1, end: 0),
            duration: Duration(milliseconds: fade),
            builder: (context, t, _) => DecoratedBox(
              decoration: BoxDecoration(
                border: Border.all(
                  width: downbeat ? 10 : 6,
                  color: EncoreColors.amber.withValues(
                    alpha: t * (downbeat ? 0.9 : 0.55),
                  ),
                ),
              ),
              child: const SizedBox.expand(),
            ),
          );
        },
      ),
    );
  }
}
