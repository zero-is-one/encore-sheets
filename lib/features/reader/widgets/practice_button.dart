import 'dart:math' as math;

import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../practice/practice_tools.dart';
import 'toolbar_button.dart';

/// The top bar's Practice button. It shows a metronome while the metronome
/// is off. While the metronome runs it turns amber and shows the tempo
/// ("108", with a dot that blinks on each beat), so you can see it's still
/// going after the popover is closed. While the linked track plays (and the
/// metronome doesn't) it shows an amber play glyph instead.
///
/// With a [label] it is a pill ("Practice"); the tempo then takes the
/// label's place, sized so nothing beside it moves. Without one it keeps the
/// 40×40 footprint of the other icon buttons.
class PracticeButton extends StatelessWidget {
  const PracticeButton({
    required this.metronome,
    required this.active,
    required this.onTap,
    this.tools,
    this.label,
    super.key,
  });

  final Metronome metronome;

  /// The reader's practice tools, for the track's play state. Optional:
  /// without it the button only follows the metronome.
  final PracticeTools? tools;

  /// The practice popover is open.
  final bool active;
  final VoidCallback onTap;

  /// Shown on a pill when the bar has room.
  final String? label;

  static const size = 40.0;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([metronome, tools?.track]),
      builder: (context, _) {
        final running = metronome.running;
        final track = tools?.track;
        final playing = !running && (track?.playing ?? false);
        final lit = running || playing;
        final l10n = context.l10n;
        final glyph = AppIcon(
          playing ? TablerIcons.player_play_filled : TablerIcons.metronome,
          size: 16 * toolbarIconScale,
          color: lit || active ? EncoreColors.amber : EncoreColors.white(0.85),
        );
        final text = label;
        return Tooltip(
          message: running
              ? l10n.toolbarPracticeMetronome(metronome.bpm)
              : playing
              ? l10n.toolbarPracticePlaying(track!.name ?? '')
              : l10n.toolbarPracticeTools,
          child: text != null
              ? ToolbarPill(
                  active: active,
                  lit: lit,
                  kind: ToolbarKind.action,
                  onTap: onTap,
                  leading: running ? _beat(6) : glyph,
                  label: _label(text, running: running, lit: lit),
                )
              : SizedBox.square(
                  dimension: size,
                  child: Tap(
                    onTap: onTap,
                    radius: 8,
                    color: toolbarFill(active: active, lit: lit),
                    border: toolbarBorder(active: active),
                    child: running ? _tempo() : Center(child: glyph),
                  ),
                ),
        );
      },
    );
  }

  /// The pill's text: [text], or the tempo over it while the metronome runs.
  Widget _label(String text, {required bool running, required bool lit}) {
    return Stack(
      alignment: AlignmentDirectional.centerStart,
      children: [
        // Holds the label's width while the tempo shows.
        Opacity(
          opacity: running ? 0 : 1,
          child: Text(
            text,
            style: toolbarLabelStyle.copyWith(
              color: toolbarForeground(active: active, lit: lit),
            ),
          ),
        ),
        if (running)
          Text(
            '${metronome.bpm}',
            maxLines: 1,
            style: toolbarLabelStyle.copyWith(
              fontWeight: FontWeight.w600,
              color: EncoreColors.amber,
            ),
          ),
      ],
    );
  }

  Widget _tempo() {
    return Stack(
      children: [
        Center(
          child: Text(
            '${metronome.bpm}',
            maxLines: 1,
            style: EncoreText.sans(
              size: 12,
              weight: FontWeight.w600,
              color: EncoreColors.amber,
            ),
          ),
        ),
        PositionedDirectional(top: 6, end: 6, child: _beat(5)),
      ],
    );
  }

  /// A dot that blinks on each beat, a size bigger on the downbeat.
  Widget _beat(double size) {
    final m = metronome;
    // Fade within the beat, never longer than 300 ms.
    final fade = math.min(300, 60000 ~/ m.bpm * 0.8).round();
    return TweenAnimationBuilder<double>(
      // A new key per beat restarts the blink.
      key: ValueKey(m.beatsCounted),
      tween: Tween(begin: 1, end: 0.25),
      duration: Duration(milliseconds: fade),
      builder: (context, t, _) => Container(
        width: m.beat == 0 ? size + 1 : size,
        height: m.beat == 0 ? size + 1 : size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: EncoreColors.amber.withValues(alpha: t),
        ),
      ),
    );
  }
}
