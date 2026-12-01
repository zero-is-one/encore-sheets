import 'package:material_ui/material_ui.dart';

import '../ink/ink_model.dart';
import '../ink/ink_painter.dart';
import 'stamps.dart';

/// Style of a text stamp (rit., cresc.) and of stamps placed before
/// Bravura ('♭', 'mf').
TextStyle textStampStyle(double size, Color color) => TextStyle(
  fontSize: size,
  color: color,
  fontWeight: FontWeight.w700,
  fontStyle: FontStyle.italic,
  fontFamily: 'serif',
);

/// Paints Bravura glyph [g] at [fontSize] (one em is a four-space staff),
/// with the middle of its ink at [center].
void paintGlyph(
  Canvas canvas,
  Offset center,
  SmuflGlyph g,
  double fontSize,
  Color color,
) {
  final tp = TextPainter(
    text: TextSpan(
      text: g.char,
      style: TextStyle(
        fontFamily: 'Bravura',
        fontSize: fontSize,
        color: color,
        height: 1,
      ),
    ),
    textDirection: TextDirection.ltr,
  )..layout();
  final baseline = tp.computeDistanceToActualBaseline(TextBaseline.alphabetic);
  final space = fontSize / 4;
  // The ink's middle, from the glyph's origin on the baseline (y down).
  final mid = Offset(
    (g.left + g.right) / 2 * space,
    -(g.top + g.bottom) / 2 * space,
  );
  tp.paint(canvas, center - mid - Offset(0, baseline));
  tp.dispose();
}

/// A stamp drawn to fit a [box]-sized square, for the palette.
class StampPreview extends StatelessWidget {
  const StampPreview({
    required this.stamp,
    required this.color,
    this.box = 30,
    super.key,
  });

  final StampDef stamp;
  final Color color;
  final double box;

  @override
  Widget build(BuildContext context) {
    if (stamp is MyStamp) {
      final items = CustomStamps.shared.byId(stamp.id)?.items ?? const [];
      return SizedBox.square(
        dimension: box,
        child: CustomPaint(painter: _InkFitPainter(items, color)),
      );
    }
    final glyph = stampGlyph(stamp.id);
    if (glyph == null) {
      return Text(
        (stamp as TextStamp).text,
        maxLines: 1,
        style: textStampStyle(15, color),
      );
    }
    // Fit the larger side in the box, but don't blow tiny marks up past
    // about real size.
    final spaces = glyph.width > glyph.height ? glyph.width : glyph.height;
    final fontSize = (box * 4 / spaces).clamp(8.0, box * 1.4);
    return SizedBox.square(
      dimension: box,
      child: CustomPaint(painter: _GlyphPainter(glyph, fontSize, color)),
    );
  }
}

/// A saved stamp's ink, scaled to fit and centred, all in [color].
class _InkFitPainter extends CustomPainter {
  _InkFitPainter(this.items, this.color);

  final List<InkItem> items;
  final Color color;

  /// A page's height for its width (pages are taken as 800 × 1035).
  static const _aspect = 1035 / 800;

  @override
  void paint(Canvas canvas, Size size) {
    if (items.isEmpty) return;
    final b = inkBounds(items);
    // The width of a page that makes the ink fit the box.
    final w = [
      if (b.width > 0) size.width / b.width,
      if (b.height > 0) size.height / (b.height * _aspect),
    ].fold(double.infinity, (a, v) => v < a ? v : a);
    if (!w.isFinite) return;
    final page = Size(w, w * _aspect);
    canvas
      ..save()
      ..translate(
        size.width / 2 - b.center.dx * page.width,
        size.height / 2 - b.center.dy * page.height,
      );
    for (final i in items) {
      paintItem(canvas, page, i.recoloured(color), w / 800, 0);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_InkFitPainter old) =>
      old.items != items || old.color != color;
}

class _GlyphPainter extends CustomPainter {
  _GlyphPainter(this.glyph, this.fontSize, this.color);

  final SmuflGlyph glyph;
  final double fontSize;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) =>
      paintGlyph(canvas, size.center(Offset.zero), glyph, fontSize, color);

  @override
  bool shouldRepaint(_GlyphPainter old) =>
      old.glyph != glyph || old.fontSize != fontSize || old.color != color;
}
