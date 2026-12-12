import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/encore_colors.dart';

/// US Letter, portrait.
const scanPageAspect = 8.5 / 11;

/// Simulated camera photo of a sheet of music lying on a desk: the page
/// tilted a little, optionally in perspective and outlined by the dashed
/// amber "detected edges" quad. Stands in for the camera feed and for
/// captured photos.
class ScanPhoto extends StatelessWidget {
  const ScanPhoto({
    required this.page,
    this.perspective = false,
    this.detectedEdges = false,
    this.filter,
    this.inset = 18,
    this.real = false,
    super.key,
  });

  /// [page] is a real photo: shown as it is, with no desk or tilt.
  final bool real;

  /// Desk visible round the page.
  final double inset;

  /// The page rendering (a PDF page in the app).
  final Widget page;

  /// Tilted away from the camera, as in a hand-held live view.
  final bool perspective;

  /// Dashed amber outline round the page.
  final bool detectedEdges;

  /// Contrast / black-and-white applied to the page.
  final ColorFilter? filter;

  @override
  Widget build(BuildContext context) {
    Widget sheet = ColoredBox(color: Colors.white, child: page);
    if (filter != null) {
      sheet = ColorFiltered(colorFilter: filter!, child: sheet);
    }
    if (real) {
      return AspectRatio(
        aspectRatio: scanPageAspect,
        child: detectedEdges
            ? CustomPaint(
                foregroundPainter: const _DashedEdgePainter(),
                child: sheet,
              )
            : sheet,
      );
    }
    sheet = DecoratedBox(
      decoration: const BoxDecoration(
        boxShadow: [
          BoxShadow(
            color: EncoreColors.scrim,
            blurRadius: 18,
            offset: Offset(4, 8),
          ),
        ],
      ),
      position: DecorationPosition.foreground,
      child: sheet,
    );
    if (detectedEdges) {
      sheet = CustomPaint(
        foregroundPainter: const _DashedEdgePainter(),
        child: sheet,
      );
    }
    final transform = Matrix4.identity()..rotateZ(-0.035);
    if (perspective) {
      transform
        ..setEntry(3, 2, 0.0012)
        ..rotateX(0.16)
        ..rotateY(-0.06);
    }
    return AspectRatio(
      aspectRatio: scanPageAspect,
      child: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF5B4A3A), Color(0xFF3A2E25), Color(0xFF2A211B)],
          ),
        ),
        child: Padding(
          padding: EdgeInsets.all(inset),
          child: Transform(
            alignment: Alignment.center,
            transform: transform,
            child: sheet,
          ),
        ),
      ),
    );
  }
}

class _DashedEdgePainter extends CustomPainter {
  const _DashedEdgePainter();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = EncoreColors.amber
      ..strokeWidth = 2.5
      ..style = PaintingStyle.stroke;
    final path = Path()..addRect((Offset.zero & size).inflate(3));
    for (final metric in path.computeMetrics()) {
      for (var d = 0.0; d < metric.length; d += 14) {
        canvas.drawPath(metric.extractPath(d, d + 8), paint);
      }
    }
    final dot = Paint()..color = EncoreColors.amber;
    for (final c in [
      const Offset(-3, -3),
      Offset(size.width + 3, -3),
      Offset(size.width + 3, size.height + 3),
      Offset(-3, size.height + 3),
    ]) {
      canvas.drawCircle(c, 5, dot);
    }
  }

  @override
  bool shouldRepaint(_DashedEdgePainter old) => false;
}
