import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';

/// Round button beside the seek bar that opens the auto-scroll transport.
/// Amber while scrolling, ringed while the transport is open.
class AutoscrollButton extends StatelessWidget {
  const AutoscrollButton({
    required this.scrolling,
    required this.open,
    required this.onTap,
    super.key,
  });

  final bool scrolling;
  final bool open;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: 'Auto-scroll',
      child: Semantics(
        button: true,
        toggled: open,
        label: 'Auto-scroll',
        child: SizedBox.square(
          dimension: 48,
          child: Tap(
            onTap: onTap,
            radius: 24,
            color: scrolling
                ? EncoreColors.amber
                : EncoreColors.ink.withValues(alpha: 0.85),
            border: Border.all(
              color: open && !scrolling
                  ? EncoreColors.amber
                  : EncoreColors.white(0.1),
            ),
            child: Center(
              child: AppIcon(
                TablerIcons.arrow_autofit_down,
                size: 16,
                color: scrolling
                    ? EncoreColors.ink
                    : open
                    ? EncoreColors.amber
                    : Colors.white,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The auto-scroll transport: play or pause, slower, the speed (seconds a
/// screen), faster, "continue to next setlist piece" (in a setlist), and
/// close.
class AutoscrollTransport extends StatelessWidget {
  const AutoscrollTransport({
    required this.scrolling,
    required this.seconds,
    required this.next,
    required this.onPlay,
    required this.onSlower,
    required this.onFaster,
    required this.onClose,
    this.onNext,
    super.key,
  });

  final bool scrolling;
  final int seconds;

  /// Carries on into the next setlist piece at the end.
  final bool next;

  /// Starts or stops scrolling.
  final VoidCallback onPlay;
  final VoidCallback onSlower;
  final VoidCallback onFaster;
  final VoidCallback onClose;

  /// Flips [next]; null outside a setlist, which hides the button.
  final VoidCallback? onNext;

  @override
  Widget build(BuildContext context) {
    Widget button(
      IconData icon,
      String tip,
      VoidCallback onTap, {
      bool on = false,
      bool lit = false,
    }) => Tooltip(
      message: tip,
      child: RoundIconButton(
        icon: icon,
        size: 40,
        iconSize: 14,
        background: on ? EncoreColors.amber : Colors.transparent,
        foreground: on
            ? EncoreColors.ink
            : lit
            ? EncoreColors.amber
            : Colors.white,
        onTap: onTap,
      ),
    );
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: EncoreColors.ink.withValues(alpha: 0.9),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: EncoreColors.white(0.1)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          button(
            scrolling ? TablerIcons.player_pause : TablerIcons.player_play,
            scrolling ? 'Stop scrolling' : 'Start scrolling',
            onPlay,
            on: true,
          ),
          const SizedBox(width: 4),
          button(TablerIcons.minus, 'Slower', onSlower),
          SizedBox(
            width: 84,
            child: Text(
              '$seconds s / screen',
              textAlign: TextAlign.center,
              style: EncoreText.sans(size: 12, weight: FontWeight.w500),
            ),
          ),
          button(TablerIcons.plus, 'Faster', onFaster),
          if (onNext case final tap?) ...[
            Container(
              width: 1,
              height: 20,
              margin: const EdgeInsets.symmetric(horizontal: 4),
              color: EncoreColors.white(0.15),
            ),
            button(
              TablerIcons.player_track_next,
              next
                  ? 'Continues to the next setlist piece'
                  : 'Stops at the end of the score',
              tap,
              lit: next,
            ),
          ],
          button(TablerIcons.x, 'Close', onClose),
        ],
      ),
    );
  }
}
