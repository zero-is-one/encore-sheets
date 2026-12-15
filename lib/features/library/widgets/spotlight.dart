import 'package:material_ui/material_ui.dart';

import '../../../core/theme/encore_colors.dart';

/// Dims everything but [hole], a rounded cut-out ringed in amber.
class SpotlightPainter extends CustomPainter {
  const SpotlightPainter({required this.hole, this.opacity = 1});

  final Rect hole;

  /// Fades the dim and the ring in together.
  final double opacity;

  static const radius = Radius.circular(14);

  @override
  void paint(Canvas canvas, Size size) {
    if (opacity <= 0) return;
    final cut = RRect.fromRectAndRadius(hole, radius);
    canvas.drawPath(
      Path()
        ..fillType = PathFillType.evenOdd
        ..addRect(Offset.zero & size)
        ..addRRect(cut),
      Paint()
        ..color = const Color(0xFF0A0B0E).withValues(alpha: 0.62 * opacity),
    );
    canvas.drawRRect(
      cut,
      Paint()
        ..color = EncoreColors.amber.withValues(alpha: opacity)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
  }

  @override
  bool shouldRepaint(SpotlightPainter old) =>
      old.hole != hole || old.opacity != opacity;
}
