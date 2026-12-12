import 'package:material_ui/material_ui.dart';

/// Brand and surface colors from the Encore Sheets design.
abstract final class EncoreColors {
  /// Brand accent (buttons, active states, setlist progress).
  static const amber = Color(0xFFF5B841);

  /// Panels, sidebar and toolbars.
  static const ink = Color(0xFF15161B);

  /// Library background.
  static const night = Color(0xFF0F1014);

  /// Reader background around pages: the Theme setting picks one of
  /// [stages].
  static Color stage = stages.first.color;

  static const stages = [
    (name: 'Graphite', color: Color(0xFF24252B)),
    (name: 'Black', color: Color(0xFF000000)),
    (name: 'Warm', color: Color(0xFF2B2622)),
    (name: 'Slate', color: Color(0xFF1E2530)),
  ];

  /// Setlist editor rows.
  static const row = Color(0xFF16171C);

  /// Page paper tones (reader display options).
  static const paperWhite = Color(0xFFFDFCF8);
  static const paperSepia = Color(0xFFF2E6CB);
  static const paperNight = Color(0xFF1D1D1F);

  static const rose = Color(0xFFFB7185);
  static const emerald = Color(0xFF34D399);
  static const sky = Color(0xFF38BDF8);

  /// Fill of a disabled button: a neutral gray (white 8%), never amber.
  /// `AmberButton` and `SoftButton` use it when they have no `onTap`.
  static const disabledFill = Color(0x14FFFFFF);

  /// Text and icons on a disabled control (white 35%).
  static const disabledText = Color(0x59FFFFFF);

  /// White at the given opacity (the design uses many white/x% layers).
  static Color white(double opacity) => Colors.white.withValues(alpha: opacity);
}
