import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/encore_colors.dart';

/// A round grip at a selection's bottom-right corner (page fractions,
/// [box]), dragged to resize it. [radius] is in logical pixels.
class ResizeHandlePainter extends CustomPainter {
  const ResizeHandlePainter(this.box);

  final Rect box;

  static const radius = 9.0;

  /// Where the grip sits for [box] on a page of [size], in pixels: just
  /// past the corner of the box drawn around the selection.
  static Offset at(Rect box, Size size) =>
      Offset(box.right * size.width + 4, box.bottom * size.height + 4);

  @override
  void paint(Canvas canvas, Size size) {
    final c = at(box, size);
    canvas
      ..drawCircle(c, radius, Paint()..color = EncoreColors.amber)
      ..drawCircle(
        c,
        radius,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = Colors.white,
      );
  }

  @override
  bool shouldRepaint(ResizeHandlePainter old) => old.box != box;
}
