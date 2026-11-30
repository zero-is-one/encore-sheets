import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';

/// How far through a page's time a timed turn is (0–1), and whole seconds
/// left before it.
typedef TurnCountdown = ({double progress, int left});

/// Round button beside the seek bar that opens the auto-advance transport.
/// Amber while running, ringed while the transport is open. Its icon shows
/// whether it will turn pages ([paged]) or scroll.
class AutoscrollButton extends StatelessWidget {
  const AutoscrollButton({
    required this.paged,
    required this.running,
    required this.open,
    required this.onTap,
    super.key,
  });

  final bool paged;
  final bool running;
  final bool open;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final name = paged ? 'Auto-turn' : 'Auto-scroll';
    return Tooltip(
      message: name,
      child: Semantics(
        button: true,
        toggled: open,
        label: name,
        child: SizedBox.square(
          dimension: 48,
          child: Tap(
            onTap: onTap,
            radius: 24,
            color: running
                ? EncoreColors.amber
                : EncoreColors.ink.withValues(alpha: 0.85),
            border: Border.all(
              color: open && !running
                  ? EncoreColors.amber
                  : EncoreColors.white(0.1),
            ),
            child: Center(
              child: AppIcon(
                paged ? TablerIcons.clock_play : TablerIcons.arrow_autofit_down,
                size: 16,
                color: running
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

/// The auto-advance transport: play or pause, slower, the speed, faster,
/// "continue to next setlist piece" (in a setlist), and close. When it
/// turns pages ([paged]) the speed is seconds a page, a ring around play
/// counts down to the next turn, and "+5 s" adds time to this page; when
/// it scrolls the speed is seconds a screen.
class AutoscrollTransport extends StatelessWidget {
  const AutoscrollTransport({
    required this.paged,
    required this.running,
    required this.seconds,
    required this.countdown,
    required this.next,
    required this.onPlay,
    required this.onSlower,
    required this.onFaster,
    required this.onAddTime,
    required this.onClose,
    this.onNext,
    super.key,
  });

  final bool paged;
  final bool running;

  /// Seconds a page ([paged]) or a screen.
  final int seconds;
  final ValueListenable<TurnCountdown> countdown;

  /// Carries on into the next setlist piece at the end.
  final bool next;

  /// Starts or stops auto-advance.
  final VoidCallback onPlay;
  final VoidCallback onSlower;
  final VoidCallback onFaster;

  /// "+5 s" on this page.
  final VoidCallback onAddTime;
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
      double size = 40,
    }) => Tooltip(
      message: tip,
      child: RoundIconButton(
        icon: icon,
        size: size,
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
    final timed = paged && running;
    final play = button(
      running ? TablerIcons.player_pause : TablerIcons.player_play,
      running
          ? (paged ? 'Stop turning' : 'Stop scrolling')
          : (paged ? 'Start turning pages' : 'Start scrolling'),
      onPlay,
      on: true,
      size: timed ? 34 : 40,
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
          if (timed)
            ValueListenableBuilder(
              valueListenable: countdown,
              builder: (context, c, child) => Semantics(
                label: '${c.left} seconds to the next page',
                child: CustomPaint(
                  painter: _RingPainter(c.progress),
                  child: SizedBox.square(
                    dimension: 40,
                    child: Center(child: child),
                  ),
                ),
              ),
              child: play,
            )
          else
            play,
          const SizedBox(width: 4),
          button(TablerIcons.minus, 'Slower', onSlower),
          SizedBox(
            width: 84,
            child: Text(
              paged ? '$seconds s / page' : '$seconds s / screen',
              textAlign: TextAlign.center,
              style: EncoreText.sans(size: 12, weight: FontWeight.w500),
            ),
          ),
          button(TablerIcons.plus, 'Faster', onFaster),
          if (timed)
            button(TablerIcons.clock_plus, '+5 s this page', onAddTime),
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

/// Amber arc filling clockwise from the top as the page's time runs out.
class _RingPainter extends CustomPainter {
  const _RingPainter(this.progress);

  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    const stroke = 2.5;
    final rect = (Offset.zero & size).deflate(stroke / 2);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round;
    canvas
      ..drawArc(
        rect,
        0,
        math.pi * 2,
        false,
        paint..color = EncoreColors.white(0.15),
      )
      ..drawArc(
        rect,
        -math.pi / 2,
        math.pi * 2 * progress,
        false,
        paint..color = EncoreColors.amber,
      );
  }

  @override
  bool shouldRepaint(_RingPainter old) => old.progress != progress;
}
