import 'dart:math' as math;

import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/widgets/encore_widgets.dart';

/// Round button beside the seek bar that opens the play card (auto-advance
/// and Perform lock). While the card is [open] it's an amber X that closes
/// it. Otherwise it's amber while auto-advance runs, and its icon shows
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
    final l10n = context.l10n;
    final name = open
        ? l10n.commonClose
        : paged
        ? l10n.autoscrollButtonTurn
        : l10n.autoscrollButtonScroll;
    final lit = open || running;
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
            color: lit
                ? EncoreColors.amber
                : EncoreColors.ink.withValues(alpha: 0.85),
            border: Border.all(
              color: lit ? EncoreColors.amber : EncoreColors.white(0.1),
            ),
            child: Center(
              child: AppIcon(
                open
                    ? TablerIcons.x
                    : paged
                    ? TablerIcons.clock_play
                    : TablerIcons.arrow_autofit_down,
                size: 16,
                color: lit ? EncoreColors.ink : Colors.white,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Amber arc filling clockwise from the top as the page's time runs out.
class CountdownRingPainter extends CustomPainter {
  const CountdownRingPainter(this.progress);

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
  bool shouldRepaint(CountdownRingPainter old) => old.progress != progress;
}
