import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/encore_colors.dart';
import '../scan_models.dart';

/// A captured [photo], filling its box. Decoded at about the size it's
/// shown at: a camera photo takes some 50 MB whole, and the strip shows
/// many at once.
class ScanPicture extends StatelessWidget {
  const ScanPicture(this.photo, {super.key});

  final Uint8List photo;

  /// Decoded widths go up in steps of this many pixels, so resizing the
  /// window doesn't decode the photo again all the time.
  static const _step = 256;

  @override
  Widget build(BuildContext context) {
    final ratio = MediaQuery.devicePixelRatioOf(context);
    return LayoutBuilder(
      builder: (_, box) => Image.memory(
        photo,
        fit: BoxFit.fill,
        gaplessPlayback: true,
        cacheWidth: box.maxWidth.isFinite && box.maxWidth > 0
            ? (box.maxWidth * ratio / _step).ceil() * _step
            : _step,
      ),
    );
  }
}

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
    this.aspect = scanPageAspect,
    super.key,
  });

  /// [page] is a real photo: shown as it is, with no desk or tilt.
  final bool real;

  /// The shape of a [real] photo ([ScanPage.aspect]).
  final double aspect;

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
        aspectRatio: aspect,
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
