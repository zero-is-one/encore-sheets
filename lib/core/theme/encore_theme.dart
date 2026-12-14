import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import 'encore_colors.dart';

/// Typography helpers: Work Sans for UI text, EB Garamond for display/serif
/// text (both bundled under assets/fonts, so they work offline),
/// Caveat for handwritten annotations.
///
/// Each style is made once and kept: lists build hundreds of them per
/// frame, and google_fonts does real work for each one asked of it.
abstract final class EncoreText {
  static final _kept = <Object, TextStyle>{};

  /// Styles kept at most: colors fade in animations, each a new one.
  static const _keepAtMost = 4000;

  static TextStyle _keep(Object key, TextStyle Function() make) {
    if (_kept[key] case final style?) return style;
    if (_kept.length >= _keepAtMost) _kept.clear();
    return _kept[key] = make();
  }

  /// The app's fonts are bundled (assets/fonts), so google_fonts never
  /// needs to download one: call once as the app starts.
  static void useBundledFonts() {
    GoogleFonts.config.allowRuntimeFetching = false;
  }

  static TextStyle sans({
    double size = TextSize.body,
    FontWeight weight = FontWeight.w400,
    Color? color,
    double? height,
    double? letterSpacing,
  }) => _keep(
    (#sans, size, weight, color, height, letterSpacing),
    () => GoogleFonts.workSans(
      fontSize: size,
      fontWeight: weight,
      color: color,
      height: height,
      letterSpacing: letterSpacing,
    ),
  );

  static TextStyle serif({
    double size = 18,
    FontWeight weight = FontWeight.w600,
    Color? color,
    double? height,
    FontStyle? style,
    double? letterSpacing,
  }) => _keep(
    (#serif, size, weight, color, height, style, letterSpacing),
    () => GoogleFonts.ebGaramond(
      fontSize: size,
      fontWeight: weight,
      color: color,
      height: height,
      fontStyle: style,
      letterSpacing: letterSpacing,
    ),
  );

  static TextStyle hand({double size = 20, Color? color}) => _keep(
    (#hand, size, color),
    () => GoogleFonts.caveat(
      fontSize: size,
      fontWeight: FontWeight.w500,
      color: color,
    ),
  );

  /// Small uppercase section label ("LIBRARY", "SETLISTS", "TOOLS"):
  /// never below 11 px, so the uppercase stays readable.
  static TextStyle label({Color? color, double size = 11}) => sans(
    size: size < 11 ? 11 : size,
    weight: FontWeight.w600,
    letterSpacing: 0.6,
    color: color ?? EncoreColors.textLabel,
  );
}

/// The type scale: every UI text size is one of these roles. Pick by role
/// (what the text is), not by pixel; a test keeps literal sizes out of
/// EncoreText calls outside lib/core/theme.
abstract final class TextSize {
  /// Badges, counts, timestamps, the smallest readable text.
  static const caption = 11.0;

  /// Secondary lines: subtitles, hints, metadata.
  static const footnote = 12.0;

  /// Compact body text: list rows, menus, chips.
  static const callout = 13.0;

  /// Body text and buttons.
  static const body = 14.0;

  /// Emphasized rows and short headings.
  static const subhead = 15.0;

  /// Card and dialog titles.
  static const title = 18.0;

  /// Screen and section headings.
  static const headline = 22.0;

  /// Large display headings.
  static const display = 30.0;

  /// Big readouts: tempo, join codes.
  static const numeral = 44.0;

  /// The largest readout: a note name in the tuner and tone panels.
  static const hero = 56.0;
}

ThemeData buildEncoreTheme() {
  final base = ThemeData(
    brightness: Brightness.dark,
    scaffoldBackgroundColor: EncoreColors.night,
    // Keyboard focus is shown by a ring (core/widgets/focus_ring.dart),
    // not by Material's focus wash.
    focusColor: Colors.transparent,
    colorScheme: const ColorScheme.dark(
      primary: EncoreColors.amber,
      onPrimary: EncoreColors.ink,
      surface: EncoreColors.ink,
    ),
  );
  return base.copyWith(
    textTheme: GoogleFonts.workSansTextTheme(base.textTheme),
    // Menu and list dividers in the same soft gray as the app's own
    // hairlines (Material's dark default reads as white).
    dividerTheme: DividerThemeData(color: EncoreColors.divider),
  );
}
