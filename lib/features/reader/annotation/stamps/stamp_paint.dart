import 'package:material_ui/material_ui.dart';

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
