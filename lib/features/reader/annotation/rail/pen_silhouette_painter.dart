import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/encore_colors.dart';

/// Paints a saved pen side-on on a 36 × 14 grid scaled to the box,
/// pointing right (mirrored when [pointsLeft]).
///
/// A round-ended pen is a hex pencil painted in its ink, with a wood cone
/// and a thick, rounded lead. A flat-ended pen is a marker whose body is
/// the ink, with a dark grip, a pale collar and a chisel. The lead and the
/// chisel are where the ink comes out: they are drawn at the pen's
/// [opacity] over a fine checkerboard, and grow as [weight] goes from 0
/// to 1. The ink parts get a pale edge so dark ink shows on the dark rail.
/// When not [lit], the whole pen is a little dimmer.
class PenSilhouettePainter extends CustomPainter {
  const PenSilhouettePainter({
    required this.ink,
    required this.flat,
    this.opacity = 1,
    this.weight = 0.3,
    this.lit = false,
    this.pointsLeft = false,
  });

  final Color ink;
  final bool flat;
  final double opacity;
  final double weight;
  final bool lit;
  final bool pointsLeft;

  static const _mid = 7.0;
  static const _checkLight = Color(0xFFECEAE4);
  static const _checkDark = Color(0xFFA19E96);

  @override
  void paint(Canvas canvas, Size size) {
    final k = size.width / 36;
    canvas
      ..save()
      ..translate(pointsLeft ? size.width : 0, (size.height - 14 * k) / 2)
      ..scale(pointsLeft ? -k : k, k);
    if (!lit) {
      canvas.saveLayer(
        null,
        Paint()..color = const Color(0xFF000000).withValues(alpha: 0.8),
      );
    }
    if (flat) {
      _marker(canvas);
    } else {
      _pencil(canvas);
    }
    if (!lit) canvas.restore();
    canvas.restore();
  }

  Paint get _solid => Paint()..color = ink.withValues(alpha: 1);

  Paint get _edge => Paint()
    ..color = EncoreColors.paperWhite.withValues(alpha: 0.75)
    ..style = PaintingStyle.stroke
    ..strokeWidth = 0.45;

  Color get _wood => lit ? const Color(0xFFEBD3A6) : const Color(0xFFC9B48E);

  /// The hex pencil: cut end, painted barrel with a light and a dark facet,
  /// the wood cone, then a blunt lead that is thicker for wider strokes.
  void _pencil(Canvas canvas) {
    final h = 2.6 + 1.8 * weight;
    final t = 1.2 + 1.2 * weight;
    const barrel = Rect.fromLTWH(1.4, 1, 17.6, 12);
    canvas
      ..drawRect(const Rect.fromLTWH(0, 1, 1.4, 12), Paint()..color = _wood)
      ..drawRect(barrel, _solid)
      ..drawRect(barrel, _edge)
      ..drawRect(
        const Rect.fromLTWH(1.4, 4.6, 17.6, 0.8),
        Paint()..color = Colors.white.withValues(alpha: 0.3),
      )
      ..drawRect(
        const Rect.fromLTWH(1.4, 8.9, 17.6, 0.8),
        Paint()..color = Colors.black.withValues(alpha: 0.18),
      )
      ..drawPath(
        Path()
          ..moveTo(19, 1)
          ..lineTo(26.5, _mid - h)
          ..lineTo(26.5, _mid + h)
          ..lineTo(19, 13)
          ..close(),
        Paint()..color = _wood,
      );
    _seeThrough(
      canvas,
      Path()
        ..moveTo(26.5, _mid - h)
        ..lineTo(33.4, _mid - t)
        ..quadraticBezierTo(35.9, _mid, 33.4, _mid + t)
        ..lineTo(26.5, _mid + h)
        ..close(),
    );
  }

  /// The marker: a glossy body in the ink with a darker grip, a pale
  /// collar, and a chisel whose cut face is taller for wider strokes.
  void _marker(Canvas canvas) {
    final body = RRect.fromRectAndRadius(
      const Rect.fromLTWH(0, 0.5, 23, 13),
      const Radius.circular(2),
    );
    final face = (2.6 + 7.4 * weight).clamp(0.0, 10.0);
    canvas
      ..drawRRect(body, _solid)
      ..drawRRect(body, _edge)
      ..drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(1.5, 2, 13, 1.6),
          const Radius.circular(0.8),
        ),
        Paint()..color = Colors.white.withValues(alpha: 0.35),
      )
      ..drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(15.5, 0.5, 7.5, 13),
          const Radius.circular(1),
        ),
        Paint()..color = Colors.black.withValues(alpha: 0.2),
      )
      ..drawRect(
        const Rect.fromLTWH(23.5, 2, 4, 10),
        Paint()
          ..color = lit ? const Color(0xFFE4E1D9) : const Color(0xFFB8B5AE),
      );
    _seeThrough(
      canvas,
      Path()
        ..moveTo(27.5, 2)
        ..lineTo(31.5, 2)
        ..lineTo(35.6, 12 - face)
        ..lineTo(35.6, 12)
        ..lineTo(27.5, 12)
        ..close(),
    );
  }

  /// Fills [shape] with the ink at [opacity] over a checkerboard, so a
  /// see-through ink shows as see-through.
  void _seeThrough(Canvas canvas, Path shape) {
    final box = shape.getBounds();
    canvas
      ..save()
      ..clipPath(shape)
      ..drawRect(box, Paint()..color = _checkLight);
    final dark = Paint()..color = _checkDark;
    for (var y = box.top.floorToDouble(); y < box.bottom; y++) {
      for (var x = box.left.floorToDouble(); x < box.right; x++) {
        if ((x + y).toInt().isEven) {
          canvas.drawRect(Rect.fromLTWH(x, y, 1, 1), dark);
        }
      }
    }
    canvas
      ..drawPath(shape, Paint()..color = ink.withValues(alpha: opacity))
      ..restore()
      ..drawPath(shape, _edge);
  }

  @override
  bool shouldRepaint(PenSilhouettePainter old) =>
      old.ink != ink ||
      old.flat != flat ||
      old.opacity != opacity ||
      old.weight != weight ||
      old.lit != lit ||
      old.pointsLeft != pointsLeft;
}
