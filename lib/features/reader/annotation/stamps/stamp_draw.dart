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

/// Paints placed stamp [id] at font size [size]: a glyph, cue or framed
/// stamp centred on [at], a text stamp hanging from it.
void paintStamp(Canvas canvas, Offset at, String id, double size, Color color) {
  if (stampGlyph(id) case final g?) {
    paintGlyph(canvas, at, g, size, color);
    return;
  }
  if (stampIcon(id) case final icon?) {
    _paintCentred(
      canvas,
      at,
      String.fromCharCode(icon.codePoint),
      TextStyle(
        fontFamily: icon.fontFamily,
        package: icon.fontPackage,
        fontSize: size,
        color: color,
        height: 1,
      ),
    );
    return;
  }
  if (framedStamp(id) case (:final frame, :final text)) {
    _paintFramed(canvas, at, frame, text, size, color);
    return;
  }
  final tp = TextPainter(
    text: TextSpan(text: id, style: textStampStyle(size, color)),
    textDirection: TextDirection.ltr,
  )..layout();
  tp.paint(canvas, at);
  tp.dispose();
}

void _paintFramed(
  Canvas canvas,
  Offset at,
  StampFrame frame,
  String text,
  double size,
  Color color,
) {
  final e = stampExtent('${frame.name}:$text', size)!;
  final box = Rect.fromCenter(center: at, width: e.width, height: e.height);
  final line = Paint()
    ..color = color
    ..style = PaintingStyle.stroke
    ..strokeWidth = size * 0.08
    ..strokeJoin = StrokeJoin.miter;
  final style = TextStyle(
    fontFamily: 'serif',
    fontWeight: FontWeight.w700,
    fontSize: size,
    color: color,
    height: 1,
  );
  switch (frame) {
    case StampFrame.box:
      canvas.drawRect(box.deflate(line.strokeWidth / 2), line);
      _paintCentred(canvas, at, text, style);
    case StampFrame.circle:
      canvas.drawCircle(at, box.width / 2 - line.strokeWidth / 2, line);
      _paintCentred(canvas, at, text, style);
    case StampFrame.ending:
      // ⌐ shaped: a hook down at the start, the line running on.
      final r = box.deflate(line.strokeWidth / 2);
      canvas.drawPath(
        Path()
          ..moveTo(r.left, r.bottom)
          ..lineTo(r.left, r.top)
          ..lineTo(r.right, r.top),
        line,
      );
      final w = framedTextWidth(text, size);
      _paintCentred(
        canvas,
        Offset(r.left + size * 0.35 + w / 2, at.dy + size * 0.1),
        text,
        style.copyWith(fontSize: size * 0.85),
      );
  }
}

void _paintCentred(Canvas canvas, Offset at, String text, TextStyle style) {
  final tp = TextPainter(
    text: TextSpan(text: text, style: style),
    textDirection: TextDirection.ltr,
  )..layout();
  tp.paint(canvas, at - Offset(tp.width / 2, tp.height / 2));
  tp.dispose();
}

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
