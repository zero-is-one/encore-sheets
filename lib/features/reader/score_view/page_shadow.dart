import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

/// The soft shadow under a page of a two-page spread.
///
/// A blur this wide is costly to draw, and a slide would draw it again
/// every frame. So it's blurred once, around a rounded square, into
/// an image ([_image]); each page then stretches that image's edges and
/// corners around itself (nine slices), which costs no more than drawing
/// any picture.
class PageShadow extends StatelessWidget {
  const PageShadow({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) =>
      CustomPaint(painter: const _ShadowPainter(), child: child);
}

/// Matches a BoxShadow of this colour, 40 blur radius, 14 down.
const _colour = Color(0x73000000);
const _blurRadius = 40.0;
const _drop = Offset(0, 14);
const _corner = 3.0;

/// How far the blur reaches past the page (3 sigma), and the image's
/// pixels per logical pixel.
final double _sigma = Shadow.convertRadiusToSigma(_blurRadius);
final double _reach = (_sigma * 3).ceilToDouble();

/// The blurred square: wide enough that its middle is the full shadow,
/// which stretches; the blur fades in over [_reach] inside its edge too.
final double _core = _reach * 2 + 16;
const _scale = 2.0;

ui.Image? _shadow;
ui.Image get _image => _shadow ??= _draw();

ui.Image _draw() {
  final side = (_reach * 2 + _core) * _scale;
  final recorder = ui.PictureRecorder();
  ui.Canvas(recorder)
    ..scale(_scale)
    ..drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(_reach, _reach, _core, _core),
        const Radius.circular(_corner),
      ),
      Paint()
        ..color = _colour
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, _sigma),
    );
  final picture = recorder.endRecording();
  final image = picture.toImageSync(side.round(), side.round());
  picture.dispose();
  return image;
}

class _ShadowPainter extends CustomPainter {
  const _ShadowPainter();

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final area = (Offset.zero & size).shift(_drop).inflate(_reach);
    // Too small for the slices: blur it directly.
    if (size.shortestSide < _reach * 2 + _corner * 2) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          (Offset.zero & size).shift(_drop),
          const Radius.circular(_corner),
        ),
        Paint()
          ..color = _colour
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, _sigma),
      );
      return;
    }
    final image = _image;
    // The middle of the image (inside the corners) stretches; the rest
    // keeps its size around the page.
    final inset = (_reach * 2 + _corner) * _scale;
    final centre = Rect.fromLTRB(
      inset,
      inset,
      image.width - inset,
      image.height - inset,
    );
    // Corners keep their size in image pixels: draw in those.
    canvas
      ..save()
      ..scale(1 / _scale)
      ..drawImageNine(
        image,
        centre,
        Rect.fromLTRB(
          area.left * _scale,
          area.top * _scale,
          area.right * _scale,
          area.bottom * _scale,
        ),
        Paint()..filterQuality = FilterQuality.medium,
      )
      ..restore();
  }

  @override
  bool shouldRepaint(_ShadowPainter old) => false;
}
