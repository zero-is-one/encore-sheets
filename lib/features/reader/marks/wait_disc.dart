import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import 'button_wait.dart';
import 'score_marks.dart';

/// An on-page button while it waits to act: the seconds or beats left, in a
/// ring that fills. Dark whatever the paper, and big enough to read from
/// the music stand even for a small button. With animations off the ring
/// fills a step at a time.
class WaitDisc extends StatelessWidget {
  const WaitDisc({
    required this.waiting,
    required this.button,
    required this.onTap,
    this.onLongPress,
    super.key,
  });

  final ButtonCountdown waiting;
  final PageButton button;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;

  /// Its width on screen.
  static double sizeFor(ButtonSize size) => switch (size) {
    ButtonSize.small => 52,
    ButtonSize.medium => 60,
    ButtonSize.large => 76,
  };

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final d = sizeFor(button.size);
    final still = MediaQuery.disableAnimationsOf(context);
    return ListenableBuilder(
      listenable: waiting,
      builder: (context, _) {
        final total = math.max(1, waiting.total);
        final from = waiting.done / total;
        final number = Center(
          child: SizedBox(
            width: d * 0.62,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                '${waiting.left}',
                textScaler: TextScaler.noScaling,
                style: EncoreText.sans(
                  size: d * 0.42,
                  weight: FontWeight.w600,
                  color: button.color,
                ),
              ),
            ),
          ),
        );
        Widget ring(double filled, Widget? child) => CustomPaint(
          painter: _RingPainter(filled: filled, color: button.color),
          child: child,
        );
        return Semantics(
          button: true,
          label: l10n.marksWaitLeft(
            button.label.isEmpty ? button.action.label(l10n) : button.label,
            waiting.left,
          ),
          excludeSemantics: true,
          onTap: onTap,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onTap,
            onLongPress: onLongPress,
            child: SizedBox.square(
              dimension: d,
              child: still
                  ? ring(from, number)
                  : TweenAnimationBuilder<double>(
                      tween: Tween(
                        begin: from,
                        end: (waiting.done + 1) / total,
                      ),
                      duration: waiting.step,
                      builder: (_, filled, child) => ring(filled, child),
                      child: number,
                    ),
            ),
          ),
        );
      },
    );
  }
}

class _RingPainter extends CustomPainter {
  const _RingPainter({required this.filled, required this.color});

  /// 0–1, clockwise from the top.
  final double filled;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final width = size.width * 0.09;
    final center = size.center(Offset.zero);
    final r = size.width / 2;
    canvas.drawCircle(center, r, Paint()..color = EncoreColors.ink);
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..color = Colors.white.withValues(alpha: 0.25);
    canvas
      ..drawCircle(center, r - width, line)
      ..drawArc(
        Rect.fromCircle(center: center, radius: r - width),
        -math.pi / 2,
        2 * math.pi * filled.clamp(0.0, 1.0),
        false,
        line..color = color,
      );
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.filled != filled || old.color != color;
}
