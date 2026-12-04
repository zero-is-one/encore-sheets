import 'package:intl/intl.dart' show Bidi;
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/encore_theme.dart';

/// Text notes laid out as they're drawn: in the handwriting face, running
/// right to left when the text is mostly in a right-to-left script
/// (Hebrew, Arabic). Sizes are in points, as on a page 800 points wide.
TextPainter inkTextPainter(String text, double size, Color color) =>
    TextPainter(
      text: TextSpan(
        text: text,
        style: EncoreText.hand(size: size, color: color),
      ),
      textDirection: inkTextDirection(text),
    )..layout();

/// Right to left for text mostly in Hebrew or Arabic.
TextDirection inkTextDirection(String text) =>
    Bidi.detectRtlDirectionality(text, isHtml: false)
    ? TextDirection.rtl
    : TextDirection.ltr;

final _sizes = <(String, double), Size>{};

/// The size a text note of [text] at [size] points takes, measured in
/// its face, so its box fits it in any script (a Chinese character is
/// about twice a Latin letter's width).
Size inkTextSize(String text, double size) {
  final key = (text, size);
  if (_sizes[key] case final s?) return s;
  if (_sizes.length > 500) _sizes.clear();
  Size measured;
  try {
    final tp = inkTextPainter(text, size, const Color(0xFF000000));
    measured = tp.size;
    tp.dispose();
  } on Object {
    measured = estimateTextSize(text, size);
  }
  return _sizes[key] = measured;
}

/// A size for [text] at [size] points without laying it out: wide
/// characters (CJK, Hangul, kana) a full em, the rest 0.6 of one.
Size estimateTextSize(String text, double size) {
  final lines = text.split('\n');
  var widest = 0.0;
  for (final line in lines) {
    var w = 0.0;
    for (final r in line.runes) {
      w += _isWide(r) ? 1.0 : 0.6;
    }
    if (w > widest) widest = w;
  }
  return Size((widest < 0.6 ? 0.6 : widest) * size, lines.length * 1.3 * size);
}

bool _isWide(int r) =>
    (r >= 0x1100 && r <= 0x11FF) || // Hangul jamo
    (r >= 0x2E80 && r <= 0x9FFF) || // CJK, kana
    (r >= 0xAC00 && r <= 0xD7A3) || // Hangul syllables
    (r >= 0xF900 && r <= 0xFAFF) ||
    (r >= 0xFF00 && r <= 0xFF60) || // full-width forms
    (r >= 0x20000 && r <= 0x3FFFF);
