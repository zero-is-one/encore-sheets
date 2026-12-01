// Plain Dart (no Flutter), so tool/smufl/gen_glyphs.dart can read it.

/// Fonts a text stamp the user makes can be set in.
enum StampFont {
  /// Bold italic serif, like rit. and cresc.
  serif,

  /// Bold sans serif.
  sans,

  /// Handwriting.
  hand,
}

/// Frames a text stamp the user makes can have.
enum TextFrame { none, box, rounded, circle }

const textPrefix = 'text:';

/// A text stamp the user made: [text] in [font], in [frame]. Stored as
/// `text:<font>,<frame>:<text>` (`text:sans,box:Tpt 2 solo`).
class StyledText {
  const StyledText(
    this.text, {
    this.font = StampFont.serif,
    this.frame = TextFrame.none,
  });

  final String text;
  final StampFont font;
  final TextFrame frame;

  String get id => '$textPrefix${font.name},${frame.name}:$text';

  /// The styled text placed stamp [id] names, or null.
  static StyledText? parse(String id) {
    if (!id.startsWith(textPrefix)) return null;
    final rest = id.substring(textPrefix.length);
    final colon = rest.indexOf(':');
    if (colon < 0 || colon == rest.length - 1) return null;
    final style = rest.substring(0, colon).split(',');
    if (style.length != 2) return null;
    final font = StampFont.values.asNameMap()[style[0]];
    final frame = TextFrame.values.asNameMap()[style[1]];
    if (font == null || frame == null) return null;
    return StyledText(rest.substring(colon + 1), font: font, frame: frame);
  }
}
