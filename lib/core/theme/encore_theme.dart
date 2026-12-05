import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import 'encore_colors.dart';

/// Typography helpers: Work Sans for UI text, EB Garamond for display/serif
/// text (both bundled under assets/fonts, so they work offline),
/// Caveat for handwritten annotations.
abstract final class EncoreText {
  static TextStyle sans({
    double size = 14,
    FontWeight weight = FontWeight.w400,
    Color? color,
    double? height,
    double? letterSpacing,
  }) => GoogleFonts.workSans(
    fontSize: size,
    fontWeight: weight,
    color: color,
    height: height,
    letterSpacing: letterSpacing,
  );

  static TextStyle serif({
    double size = 18,
    FontWeight weight = FontWeight.w600,
    Color? color,
    double? height,
    FontStyle? style,
    double? letterSpacing,
  }) => GoogleFonts.ebGaramond(
    fontSize: size,
    fontWeight: weight,
    color: color,
    height: height,
    fontStyle: style,
    letterSpacing: letterSpacing,
  );

  static TextStyle hand({double size = 20, Color? color}) => GoogleFonts.caveat(
    fontSize: size,
    fontWeight: FontWeight.w500,
    color: color,
  );

  /// Small uppercase section label ("LIBRARY", "SETLISTS", "TOOLS").
  static TextStyle label({Color? color, double size = 10.5}) => sans(
    size: size,
    weight: FontWeight.w600,
    letterSpacing: 0.6,
    color: color ?? EncoreColors.white(0.4),
  );
}

ThemeData buildEncoreTheme() {
  final base = ThemeData(
    brightness: Brightness.dark,
    scaffoldBackgroundColor: EncoreColors.night,
    colorScheme: const ColorScheme.dark(
      primary: EncoreColors.amber,
      onPrimary: EncoreColors.ink,
      surface: EncoreColors.ink,
    ),
  );
  return base.copyWith(
    textTheme: GoogleFonts.workSansTextTheme(base.textTheme),
  );
}
