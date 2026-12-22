import 'package:material_ui/material_ui.dart';

import '../ink/ink_tone.dart';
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

/// The size text stamp [text] is painted at, at font size [size].
Size textStampSize(String text, double size) {
  final (tp, _) = _laidOut(text, textStampStyle(size, Colors.black));
  return tp.size * (size / _ref);
}

/// Paints placed stamp [id] at font size [size]: a glyph, cue or framed
/// stamp centred on [at], a text stamp hanging from it. [color] is its own;
/// it shows as the paper's [tone] has it.
void paintStamp(
  Canvas canvas,
  Offset at,
  String id,
  double size,
  Color color, {
  InkTone? tone,
}) {
  if (tone != null) color = tone.mark(color);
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
  if (StampImages.shared.forId(id) case final img?) {
    _paintImage(canvas, at, img, size, color, tone);
    return;
  }
  // A picture this device was never sent: nothing, rather than its id.
  if (id.startsWith(imagePrefix)) return;
  if (StyledText.parse(id) case final t?) {
    _paintStyled(canvas, at, t, size, color);
    return;
  }
  _paintScaled(canvas, at, id, textStampStyle(size, color), Offset.zero);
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

/// A picture, [size] high, centred on [at]: ink only in [color], or in
/// its own colours at [color]'s opacity ([InkTone.picture] on dark paper).
/// Nothing until it has decoded.
void _paintImage(
  Canvas canvas,
  Offset at,
  StampImage img,
  double size,
  Color color,
  InkTone? tone,
) {
  final image = StampImages.shared.decoded(img);
  if (image == null) return;
  final dst = Rect.fromCenter(
    center: at,
    width: size * img.aspect,
    height: size,
  );
  final src = Rect.fromLTWH(
    0,
    0,
    image.width.toDouble(),
    image.height.toDouble(),
  );
  final paint = Paint()..filterQuality = FilterQuality.medium;
  if (img.tint) {
    paint.colorFilter = ColorFilter.mode(color, BlendMode.srcIn);
  } else if (tone?.picture(color.a) case final filter?) {
    paint.colorFilter = filter;
  } else {
    paint.color = Color.fromRGBO(0, 0, 0, color.a);
  }
  canvas.drawImageRect(image, src, dst, paint);
}

/// A text stamp the user made, centred on [at], in its frame.
void _paintStyled(
  Canvas canvas,
  Offset at,
  StyledText t,
  double size,
  Color color,
) {
  final e = styledTextExtent(t, size);
  final box = Rect.fromCenter(center: at, width: e.width, height: e.height);
  final line = Paint()
    ..color = color
    ..style = PaintingStyle.stroke
    ..strokeWidth = size * 0.07;
  final r = box.deflate(line.strokeWidth / 2);
  switch (t.frame) {
    case TextFrame.none:
      break;
    case TextFrame.box:
      canvas.drawRect(r, line);
    case TextFrame.rounded:
      canvas.drawRRect(
        RRect.fromRectAndRadius(r, Radius.circular(size * 0.35)),
        line,
      );
    case TextFrame.circle:
      canvas.drawOval(r, line);
  }
  _paintCentred(canvas, at, t.text, styledTextStyle(t.font, size, color));
}

void _paintCentred(Canvas canvas, Offset at, String text, TextStyle style) =>
    _paintScaled(canvas, at, text, style, const Offset(0.5, 0.5));

/// Paints Bravura glyph [g] at [fontSize] (one em is a four-space staff),
/// with the middle of its ink at [center].
void paintGlyph(
  Canvas canvas,
  Offset center,
  SmuflGlyph g,
  double fontSize,
  Color color,
) {
  if (fontSize <= 0) return;
  final style = TextStyle(
    fontFamily: 'Bravura',
    fontSize: fontSize,
    color: color,
    height: 1,
  );
  final (tp, baseline) = _laidOut(g.char, style);
  final k = fontSize / _ref;
  final space = fontSize / 4;
  // The ink's middle, from the glyph's origin on the baseline (y down).
  final mid = Offset(
    (g.left + g.right) / 2 * space,
    -(g.top + g.bottom) / 2 * space,
  );
  final origin = center - mid - Offset(0, baseline * k);
  canvas
    ..save()
    ..translate(origin.dx, origin.dy)
    ..scale(k);
  tp.paint(canvas, Offset.zero);
  canvas.restore();
}

/// Paints [text] in [style] at [at], shifted back by [anchor] (fractions
/// of its size: 0.5, 0.5 centres it).
void _paintScaled(
  Canvas canvas,
  Offset at,
  String text,
  TextStyle style,
  Offset anchor,
) {
  final size = style.fontSize ?? 14;
  if (size <= 0) return;
  final (tp, _) = _laidOut(text, style);
  final k = size / _ref;
  canvas
    ..save()
    ..translate(at.dx, at.dy)
    ..scale(k)
    ..translate(-tp.width * anchor.dx, -tp.height * anchor.dy);
  tp.paint(canvas, Offset.zero);
  canvas.restore();
}

/// Stamp text is laid out once at this font size and scaled to the size
/// it's drawn at, so redrawing or zooming a page full of stamps doesn't
/// lay their text out again every frame.
const _ref = 64.0;

/// How many laid-out texts are kept (a few pages of stamps, in a few
/// colors).
const _keep = 256;

/// Laid-out stamp text and its baseline, by text and style at [_ref];
/// the most recently used last.
final _laid = <(String, TextStyle), (TextPainter, double)>{};
var _watchingFonts = false;

/// [text] in [style] laid out at [_ref] (the style's own size only
/// scales it), and its baseline at that size.
(TextPainter, double) _laidOut(String text, TextStyle style) {
  if (!_watchingFonts) {
    _watchingFonts = true;
    // A font that arrives later (Work Sans, Caveat) lays out differently.
    PaintingBinding.instance.systemFonts.addListener(_forgetLaidOut);
  }
  final key = (text, style.copyWith(fontSize: _ref));
  if (_laid.remove(key) case final hit?) return _laid[key] = hit;
  if (_laid.length >= _keep) _laid.remove(_laid.keys.first)!.$1.dispose();
  final tp = TextPainter(
    text: TextSpan(text: text, style: key.$2),
    textDirection: TextDirection.ltr,
  )..layout();
  return _laid[key] = (
    tp,
    tp.computeDistanceToActualBaseline(TextBaseline.alphabetic),
  );
}

void _forgetLaidOut() {
  for (final (tp, _) in _laid.values) {
    tp.dispose();
  }
  _laid.clear();
}
