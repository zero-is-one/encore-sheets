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

  // Role tokens. UI code picks the role, never an opacity: the white(x)
  // layers of the design reduced to a few steps, so text, fills and lines
  // stay consistent across screens.

  /// Titles and the main text of a row.
  static Color get textPrimary => white(0.85);

  /// Body text and the icons beside it.
  static Color get textSecondary => white(0.7);

  /// Supporting text: subtitles, values, captions.
  static Color get textTertiary => white(0.6);

  /// Quiet text: hints, counts, metadata.
  static Color get textMuted => white(0.5);

  /// The quietest text: placeholders and secondary metadata.
  static Color get textFaint => white(0.45);

  /// Decorative icons and strokes, never text.
  static Color get iconFaint => white(0.3);

  /// The faintest surface: wells and resting rows.
  static Color get fillFaint => white(0.04);

  /// A resting control or card surface.
  static Color get fill => white(0.06);

  /// A raised surface: hovered rows, chips, inputs.
  static Color get fillRaised => white(0.08);

  /// A pressed, open or chosen surface.
  static Color get fillActive => white(0.12);

  /// The strongest neutral fill: tracks, handles, selected chips.
  static Color get fillStrong => white(0.18);

  /// Hairlines between rows and around cards.
  static Color get divider => white(0.08);

  /// Outlines of controls (inputs, outlined buttons).
  static Color get border => white(0.12);

  /// Dims what's behind a dialog or sheet.
  static const scrim = Color(0x99000000);

  /// A lighter dim, behind popovers and cards.
  static const scrimLight = Color(0x66000000);

  /// Drop shadow under a floating surface.
  static const shadow = Color(0x80000000);

  /// A soft drop shadow under small floating controls.
  static const shadowSoft = Color(0x40000000);

  /// White at the given opacity. Only for the theme and for values that
  /// animate (a fade), where a role token doesn't fit.
  static Color white(double opacity) => Colors.white.withValues(alpha: opacity);
}
