import 'package:flutter/widgets.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';

import '../../../../core/theme/encore_theme.dart';
import 'smufl_glyph.dart';
import 'smufl_glyphs.g.dart';
import 'stamp_catalog.dart';
import 'stamp_images.dart';
import 'styled_text.dart';

/// Tabler icons the Cues tab draws, by the name an [IconStamp] stores.
const stampIcons = <String, IconData>{
  'eyeglass': TablerIcons.eyeglass,
  'eye': TablerIcons.eye,
  'ear': TablerIcons.ear,
  'wind': TablerIcons.wind,
  'alert_triangle': TablerIcons.alert_triangle,
  'hand_stop': TablerIcons.hand_stop,
  'player_pause': TablerIcons.player_pause,
  'metronome': TablerIcons.metronome,
  'microphone': TablerIcons.microphone,
  'bell': TablerIcons.bell,
  'star': TablerIcons.star,
  'check': TablerIcons.check,
  'question_mark': TablerIcons.question_mark,
  'mood_smile': TablerIcons.mood_smile,
  'arrow_narrow_up': TablerIcons.arrow_narrow_up,
  'arrow_narrow_down': TablerIcons.arrow_narrow_down,
  'arrow_narrow_right': TablerIcons.arrow_narrow_right,
  'arrows_horizontal': TablerIcons.arrows_horizontal,
};

/// The Bravura glyph a placed stamp's text names (`smufl:<name>`), or null
/// for a text stamp (and stamps placed before Bravura: '♭', 'mf').
SmuflGlyph? stampGlyph(String id) => id.startsWith(smuflPrefix)
    ? smuflGlyphs[id.substring(smuflPrefix.length)]
    : null;

/// The icon a placed cue stamp (`icon:<name>`) draws, or null.
IconData? stampIcon(String id) => id.startsWith(iconPrefix)
    ? stampIcons[id.substring(iconPrefix.length)]
    : null;

/// Rough width of [text] in upright bold serif at font size [size].
double framedTextWidth(String text, double size) =>
    text.length.clamp(1, 12) * size * 0.62;

/// The ink box of a stamp centred on its point, in design points (a page
/// is 800 wide) at font size [size]; null for a text stamp, which hangs
/// down and right from its point.
Size? stampExtent(String id, double size) {
  if (stampGlyph(id) case final g?) {
    final space = size / 4;
    return Size(g.width * space, g.height * space);
  }
  if (stampIcon(id) != null) return Size.square(size);
  if (StampImages.shared.forId(id) case final img?) {
    return Size(size * img.aspect, size);
  }
  if (StyledText.parse(id) case final t?) return styledTextExtent(t, size);
  if (framedStamp(id) case (:final frame, :final text)) {
    final w = framedTextWidth(text, size);
    return switch (frame) {
      StampFrame.box => Size(
        (w + size * 0.6).clamp(size * 1.25, double.infinity),
        size * 1.35,
      ),
      StampFrame.circle => Size.square(
        (w + size * 0.5).clamp(size * 1.3, double.infinity),
      ),
      StampFrame.ending => Size(w + size * 3, size * 1.4),
    };
  }
  return null;
}

/// Font size of a newly placed stamp when the palette's size is [size]:
/// one em of a glyph is a staff of four spaces; text, cues and frames are
/// set smaller so they sit at about the same height.
double stampFontSize(String id, double size) {
  if (stampGlyph(id) != null) return size;
  if (stampIcon(id) != null) return size * 0.7;
  if (framedStamp(id) != null) return size * 0.5;
  if (StampImages.shared.forId(id) != null) return size;
  if (StyledText.parse(id) != null) return size * 0.6;
  return size * 0.75;
}

/// The style of a text stamp the user made, in [font] at [size].
TextStyle styledTextStyle(StampFont font, double size, Color color) =>
    switch (font) {
      StampFont.serif => TextStyle(
        fontSize: size,
        color: color,
        fontWeight: FontWeight.w700,
        fontStyle: FontStyle.italic,
        fontFamily: 'serif',
        height: 1.15,
      ),
      StampFont.sans => EncoreText.sans(
        size: size,
        weight: FontWeight.w700,
        color: color,
      ).copyWith(height: 1.15),
      StampFont.hand => EncoreText.hand(
        size: size * 1.2,
        color: color,
      ).copyWith(height: 1.15),
    };

/// Size of [t]'s text alone at font size 100, measured once per text (and
/// again once a face loads: it measures differently).
final _measured = <String, Size>{};
var _watchingFonts = false;

Size _textSize(StyledText t, double size) {
  if (!_watchingFonts) {
    _watchingFonts = true;
    PaintingBinding.instance.systemFonts.addListener(_measured.clear);
  }
  final at100 = _measured.putIfAbsent(t.id, () {
    final tp = TextPainter(
      text: TextSpan(
        text: t.text,
        style: styledTextStyle(t.font, 100, const Color(0xFF000000)),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    final s = tp.size;
    tp.dispose();
    return s;
  });
  return at100 * (size / 100);
}

/// The ink box of text stamp [t] at font size [size], frame included.
Size styledTextExtent(StyledText t, double size) {
  final text = _textSize(t, size);
  final pad = size * 0.3;
  return switch (t.frame) {
    TextFrame.none => text,
    TextFrame.box ||
    TextFrame.rounded => Size(text.width + pad * 2, text.height + pad),
    TextFrame.circle => Size(
      text.width * 1.15 + pad * 2,
      text.height * 1.2 + pad * 1.5,
    ),
  };
}
