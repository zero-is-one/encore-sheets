import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/encore_colors.dart';
import '../../../../core/theme/encore_theme.dart';
import '../../../../core/widgets/encore_switch.dart';
import '../../../../core/widgets/encore_widgets.dart';
import '../ink/ink_paint_parts.dart' as ink;

/// A wave in the pen's [color], [width] and [opacity], dashed when
/// [dashed], its ends cut square when [flat]. It is as thick as on the
/// page, so a wide pen's runs past the sample: clip it.
class PenSamplePainter extends CustomPainter {
  const PenSamplePainter({
    required this.color,
    required this.width,
    required this.scale,
    required this.opacity,
    this.dashed = false,
    this.flat = false,
  });

  final Color color;
  final double width;

  /// Pixels per point of [width] on the page, read when painting.
  final double Function() scale;
  final double opacity;
  final bool dashed;
  final bool flat;

  @override
  void paint(Canvas canvas, Size size) {
    final w = width * scale();
    // The ends stay in view until the pen is too wide for that.
    final inset = math.min(w / 2 + 2, size.width * 0.25);
    final path = Path()
      ..moveTo(inset, size.height * 0.7)
      ..cubicTo(
        size.width * 0.35,
        0,
        size.width * 0.6,
        size.height,
        size.width - inset,
        size.height * 0.3,
      );
    final paint = Paint()
      ..color = color.withValues(alpha: opacity)
      ..strokeWidth = w
      ..style = PaintingStyle.stroke
      ..strokeCap = flat ? StrokeCap.butt : StrokeCap.round;
    canvas.drawPath(dashed ? ink.dashed(path, w) : path, paint);
  }

  // The page may have been resized or zoomed since.
  @override
  bool shouldRepaint(PenSamplePainter old) => true;
}

/// The width of a pen setting's label, the same as a slider's, so every
/// line of the pen editor lines up.
const penLabelWidth = 86.0;

TextStyle _labelStyle() =>
    EncoreText.sans(size: TextSize.footnote, color: EncoreColors.textTertiary);

/// One setting of a saved pen on a single line: its [label], then
/// [child] (segments, usually).
class PenLine extends StatelessWidget {
  const PenLine({required this.label, required this.child, super.key});

  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: const BoxConstraints(minHeight: 44),
    child: Row(
      children: [
        SizedBox(
          width: penLabelWidth,
          child: Text(label, style: _labelStyle()),
        ),
        Expanded(child: child),
      ],
    ),
  );
}

/// A switch on a single line: [label], a quieter [note] if there is one,
/// then the switch at the end. The whole line toggles.
class PenSwitchLine extends StatelessWidget {
  const PenSwitchLine({
    required this.label,
    required this.value,
    required this.onTap,
    this.note,
    super.key,
  });

  final String label;
  final String? note;
  final bool value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    toggled: value,
    label: [label, ?note].join(', '),
    excludeSemantics: true,
    child: Tap(
      onTap: onTap,
      radius: 8,
      child: SizedBox(
        height: 44,
        child: Row(
          children: [
            if (note case final note?) ...[
              Flexible(child: Text(label, style: _labelStyle())),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  note,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: EncoreText.sans(
                    size: TextSize.caption,
                    color: EncoreColors.textMuted,
                  ),
                ),
              ),
              const SizedBox(width: 8),
            ] else
              Expanded(child: Text(label, style: _labelStyle())),
            // The line takes the tap; the switch only shows the state.
            EncoreSwitch(value: value, onTap: onTap, standalone: false),
          ],
        ),
      ),
    ),
  );
}
