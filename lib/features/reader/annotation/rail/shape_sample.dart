import 'package:material_ui/material_ui.dart';

import '../../../../core/pdf/page_shape.dart';
import '../../../../core/theme/encore_colors.dart';
import '../../../../core/theme/ink_colors.dart';
import '../ink/ink_painter.dart';
import '../shape_kind.dart';
import 'shape_look.dart';

/// [kind] drawn in [look] over a little music, as it would be on a page
/// 800 wide.
class ShapeSample extends StatelessWidget {
  const ShapeSample({
    required this.kind,
    required this.look,
    required this.size,
    super.key,
  });

  final ShapeKind kind;
  final ShapeLook look;
  final Size size;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: CustomPaint(size: size, painter: _SamplePainter(kind, look)),
    ),
  );
}

class _SamplePainter extends CustomPainter {
  const _SamplePainter(this.kind, this.look);

  final ShapeKind kind;
  final ShapeLook look;

  static const _page = Size(800, 800 / letterAspect);

  /// Where the drag that draws [kind] starts and ends, in pixels.
  (Offset, Offset) _drag(Size size) {
    final c = size.center(Offset.zero);
    final w = size.width * 0.3;
    Offset at(double dx, double dy) => c + Offset(dx, dy);
    return switch (kind) {
      ShapeKind.line ||
      ShapeKind.arrow ||
      ShapeKind.twoWay => (at(-w, 10), at(w, -10)),
      ShapeKind.slur || ShapeKind.curvedArrow => (at(-w, 10), at(w, 10)),
      ShapeKind.crescendo || ShapeKind.diminuendo => (at(-w, 0), at(w, 0)),
      ShapeKind.star => (at(-17, -16), at(17, 16)),
      ShapeKind.pedal => (at(-w, 10), at(w, 20)),
      ShapeKind.bracket || ShapeKind.brace => (at(-w, -16), at(-w + 9, 16)),
      ShapeKind.rectangle ||
      ShapeKind.rounded ||
      ShapeKind.ellipse ||
      ShapeKind.cut ||
      ShapeKind.volta => (at(-w, -16), at(w, 16)),
    };
  }

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    canvas
      ..clipRect(Offset.zero & size)
      ..drawRect(Offset.zero & size, Paint()..color = EncoreColors.paperWhite);
    final ink = Paint()
      ..color = InkColors.black
      ..strokeWidth = 1;
    final staff = Paint()
      ..color = InkColors.black.withValues(alpha: 0.5)
      ..strokeWidth = 0.6;
    for (var n = -2; n <= 2; n++) {
      final y = c.dy + n * 6;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), staff);
    }
    for (final (x, y) in const [(-0.18, 3.0), (0.0, -3.0), (0.18, 0.0)]) {
      final at = c + Offset(x * size.width, y);
      canvas
        ..drawOval(Rect.fromCenter(center: at, width: 7.6, height: 5.6), ink)
        ..drawLine(at + const Offset(3.4, 0), at + const Offset(3.4, -15), ink);
    }
    final (a, b) = _drag(size);
    Offset onPage(Offset p) => Offset(p.dx / _page.width, p.dy / _page.height);
    paintItem(canvas, _page, look.ink(kind, onPage(a), onPage(b)), 1, 0);
  }

  @override
  bool shouldRepaint(_SamplePainter old) =>
      old.kind != kind || old.look != look;
}
