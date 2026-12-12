import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/no_runt.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';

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

/// The card under the spotlit button: a title and a line on what it does,
/// with a pointer up to the button's middle at [pointAt] (x, in the card's
/// own coordinates).
class SpotlightCard extends StatelessWidget {
  const SpotlightCard({
    required this.title,
    required this.body,
    required this.pointAt,
    super.key,
  });

  final String title;
  final String body;
  final double pointAt;

  static const width = 304.0;
  static const _fill = Color(0xFF2E2F36);

  /// How far the pointer reaches above the card.
  static const pointer = 8.0;

  @override
  Widget build(BuildContext context) {
    final edge = BorderSide(color: EncoreColors.border);
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Container(
          width: width,
          padding: const EdgeInsets.fromLTRB(22, 20, 22, 18),
          decoration: BoxDecoration(
            color: _fill,
            borderRadius: BorderRadius.circular(14),
            border: Border.fromBorderSide(edge),
            boxShadow: const [
              BoxShadow(
                color: Color(0x73000000),
                blurRadius: 40,
                offset: Offset(0, 12),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            spacing: 10,
            children: [
              Text(
                noRunt(title),
                style: EncoreText.serif(
                  size: TextSize.headline,
                  weight: FontWeight.w500,
                  height: 1.2,
                  color: Colors.white,
                ),
              ),
              Text(
                noRunt(body),
                style: EncoreText.sans(
                  size: TextSize.callout,
                  height: 1.5,
                  color: EncoreColors.textSecondary,
                ),
              ),
            ],
          ),
        ),
        // A square turned on its corner, edged on the two sides that show.
        Positioned(
          left: (pointAt - 7).clamp(16.0, width - 30),
          top: -pointer + 1,
          child: Transform.rotate(
            angle: math.pi / 4,
            child: Container(
              width: 14,
              height: 14,
              decoration: BoxDecoration(
                color: _fill,
                border: Border(left: edge, top: edge),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
