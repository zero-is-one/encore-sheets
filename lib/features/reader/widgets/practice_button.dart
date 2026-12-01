import 'dart:math' as math;

import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../practice/practice_tools.dart';

/// The top bar's Practice button. It shows a piano while the metronome is
/// off. While the metronome runs it turns into an amber tempo chip ("108",
/// with a dot that blinks on each beat), so you can see it's still going
/// after the popover is closed. While the linked track plays (and the
/// metronome doesn't) it shows an amber play glyph instead. Both keep the
/// same 40×40 footprint as the other toolbar buttons, so nothing beside it
/// moves.
class PracticeButton extends StatelessWidget {
  const PracticeButton({
    required this.metronome,
    required this.active,
    required this.onTap,
    this.tools,
    super.key,
  });

  final Metronome metronome;

  /// The reader's practice tools, for the track's play state. Optional:
  /// without it the button only follows the metronome.
  final PracticeTools? tools;

  /// The practice popover is open.
  final bool active;
  final VoidCallback onTap;

  static const size = 40.0;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([metronome, tools?.track]),
      builder: (context, _) {
        final running = metronome.running;
        final track = tools?.track;
        final playing = !running && (track?.playing ?? false);
        final l10n = context.l10n;
        return Tooltip(
          message: running
              ? l10n.toolbarPracticeMetronome(metronome.bpm)
              : playing
              ? l10n.toolbarPracticePlaying(track!.name ?? '')
              : l10n.toolbarPracticeTools,
          child: SizedBox.square(
            dimension: size,
            child: Tap(
              onTap: onTap,
              radius: 8,
              color: running || playing
                  ? EncoreColors.amber.withValues(alpha: active ? 0.26 : 0.15)
                  : active
                  ? EncoreColors.white(0.1)
                  : Colors.transparent,
              child: running
                  ? _tempo()
                  : Center(
                      child: AppIcon(
                        playing
                            ? TablerIcons.player_play_filled
                            : TablerIcons.piano,
                        size: 16,
                        color: playing
                            ? EncoreColors.amber
                            : EncoreColors.white(0.85),
                      ),
                    ),
            ),
          ),
        );
      },
    );
  }

  Widget _tempo() {
    final m = metronome;
    // Fade within the beat, never longer than 300 ms.
    final fade = math.min(300, 60000 ~/ m.bpm * 0.8).round();
    return Stack(
      children: [
        Center(
          child: Text(
            '${m.bpm}',
            maxLines: 1,
            style: EncoreText.sans(
              size: 12,
              weight: FontWeight.w600,
              color: EncoreColors.amber,
            ),
          ),
        ),
        PositionedDirectional(
          top: 6,
          end: 6,
          child: TweenAnimationBuilder<double>(
            // A new key per beat restarts the blink.
            key: ValueKey(m.beatsCounted),
            tween: Tween(begin: 1, end: 0.25),
            duration: Duration(milliseconds: fade),
            builder: (context, t, _) => Container(
              width: m.beat == 0 ? 6 : 5,
              height: m.beat == 0 ? 6 : 5,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: EncoreColors.amber.withValues(alpha: t),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
