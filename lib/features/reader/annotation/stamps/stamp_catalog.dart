// Plain Dart (no Flutter), so tool/smufl/gen_glyphs.dart can read it.

export 'stamp_categories.dart';

/// One stamp in the palette: a SMuFL glyph drawn in Bravura, or a text
/// marking. [id] is what a placed stamp stores; [terms] are extra words
/// search matches (a glyph's SMuFL description is matched too).
sealed class StampDef {
  const StampDef({this.terms = ''});

  final String terms;
  String get id;
}

/// A SMuFL glyph, by its SMuFL name (e.g. `dynamicMF`). Stored as
/// `smufl:<name>`, so the font or its codepoints can change later.
class GlyphStamp extends StampDef {
  const GlyphStamp(this.name, {super.terms});

  final String name;

  @override
  String get id => '$smuflPrefix$name';
}

/// A text marking (rit., cresc.), drawn in italic serif.
class TextStamp extends StampDef {
  const TextStamp(this.text, {super.terms});

  final String text;

  @override
  String get id => text;
}

/// A drawn cue (glasses, a warning sign), by its Tabler icon name (see
/// `stampIcons`), stored as `icon:<name>`. [label] is its name.
class IconStamp extends StampDef {
  const IconStamp(this.name, this.label, {super.terms});

  final String name;
  final String label;

  @override
  String get id => '$iconPrefix$name';
}

/// How a [FramedStamp]'s text is framed.
enum StampFrame {
  /// A rehearsal letter or bar number.
  box,

  /// A string number.
  circle,

  /// A first or second ending's bracket.
  ending,
}

/// Upright text in a frame: a boxed rehearsal letter, a circled string
/// number, an ending. Stored as `<frame>:<text>` (`box:A`, `circle:2`).
class FramedStamp extends StampDef {
  const FramedStamp(this.text, this.frame, {super.terms});

  final String text;
  final StampFrame frame;

  @override
  String get id => '${frame.name}:$text';
}

/// The frame and text a framed stamp's [id] names, or null.
({StampFrame frame, String text})? framedStamp(String id) {
  final colon = id.indexOf(':');
  if (colon < 1 || colon == id.length - 1) return null;
  final frame = StampFrame.values.asNameMap()[id.substring(0, colon)];
  if (frame == null) return null;
  return (frame: frame, text: id.substring(colon + 1));
}

/// A stamp the user saved from their own ink (see `custom_stamps.dart`),
/// stored as `mine:<n>`.
class MyStamp extends StampDef {
  const MyStamp(this.id, this.name);

  @override
  final String id;
  final String name;

  @override
  String get terms => name;
}

const smuflPrefix = 'smufl:';
const minePrefix = 'mine:';
const iconPrefix = 'icon:';

/// A palette tab. [name] is its id; `stampTabLabel` (stamp_tabs.dart)
/// gives the name shown, so a new category needs a string there too.
class StampCategory {
  const StampCategory(this.name, this.stamps);

  final String name;
  final List<StampDef> stamps;
}
