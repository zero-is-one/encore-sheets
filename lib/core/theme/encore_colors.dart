import 'package:material_ui/material_ui.dart';

/// Brand and surface colors from the Encore Sheets design.
abstract final class EncoreColors {
  // What each color means. A color has one meaning in the whole app, so
  // pick it by what it says, not by how it looks: amber only for what can be
  // pressed or is on, [here] for what's open, [setlist] for setlists,
  // [attention] for a warning, emerald for done, rose for failed or delete.

  /// Something to press, or that's chosen, on or running.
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

  /// Gray laid over the paper tone of a page whose music is not open yet.
  static const pageWaiting = Color(0x26808080);

  /// What's open in the reader, and the place it's at.
  static const here = Color(0xFFFFFFFF);

  /// The row of what's open (white 7%), with a `HereBar`.
  static const hereFill = Color(0x12FFFFFF);

  /// Setlists: their name, icon and progress. No category has it.
  static const setlist = Color(0xFFB79CFF);

  /// A warning: something the user should look at, though nothing failed.
  static const attention = Color(0xFFFB8A4C);

  /// Audio files, wherever kinds of files are told apart.
  static const audio = Color(0xFF5EEAD4);

  /// Backups and the Trash among those kinds. Not emerald and rose: they
  /// say what a file is, not how it's doing.
  static const backupFiles = Color(0xFF7C9CFA);
  static const trashFiles = Color(0xFF6D6E76);

  /// Failed, delete or recording.
  static const rose = Color(0xFFFB7185);

  /// Done, all right or in tune.
  static const emerald = Color(0xFF34D399);

  /// Suggested or worked out by the app, and the count-in.
  static const sky = Color(0xFF38BDF8);

  /// Behind the words that match a search, which turn white ([matchStyle]).
  static const matchFill = Color(0x38FFFFFF);

  /// [style] for the part of a text that matches a search.
  static TextStyle matchStyle(TextStyle style) =>
      style.copyWith(color: Colors.white, backgroundColor: matchFill);

  /// Fill of a disabled button: a neutral gray (white 8%), never amber.
  /// `AmberButton` and `SoftButton` use it when they have no `onTap`.
  static const disabledFill = Color(0x14FFFFFF);

  /// Text and icons on a disabled control (white 35%).
  static const disabledText = Color(0x59FFFFFF);

  // Role tokens. UI code picks the role, never an opacity: the white(x)
  // layers of the design reduced to a few steps, so text, fills and lines
  // stay consistent across screens. Text never goes below white 50%
  // (5.3:1 on ink); disabled controls use [disabledText].

  /// Higher contrast: text and lines step up. Set by `HighContrastScope`
  /// from the system setting or Settings › Accessibility.
  static bool highContrast = false;

  static Color _step(double normal, double high) =>
      white(highContrast ? high : normal);

  /// Titles and the main text of a row.
  static Color get textPrimary => _step(0.85, 1);

  /// Body text and the icons beside it.
  static Color get textSecondary => _step(0.7, 0.9);

  /// Something that sorts itself out: saving, or waiting for Wi‑Fi.
  static Color get waiting => textTertiary;

  /// Supporting text: subtitles, values, captions.
  static Color get textTertiary => _step(0.6, 0.8);

  /// Small uppercase section labels ([EncoreText.label]).
  static Color get textLabel => _step(0.55, 0.75);

  /// The quietest text: hints, counts, metadata, placeholders.
  static Color get textMuted => _step(0.5, 0.7);

  /// Decorative icons and strokes, never text.
  static Color get iconFaint => _step(0.3, 0.5);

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
  static Color get divider => _step(0.08, 0.2);

  /// Outlines of controls (inputs, outlined buttons).
  static Color get border => _step(0.12, 0.3);

  /// Dims what's behind a dialog or sheet.
  static const scrim = Color(0x99000000);

  /// A lighter dim, behind popovers and cards.
  static const scrimLight = Color(0x66000000);

  /// The faintest dim, over a page that can still be read.
  static const scrimFaint = Color(0x40000000);

  /// Drop shadow under a floating surface.
  static const shadow = Color(0x80000000);

  /// The shadow of pages being dragged.
  static const shadowDrag = Color(0x59000000);

  /// A soft drop shadow under small floating controls.
  static const shadowSoft = Color(0x40000000);

  /// Text on an alert's rose tint.
  static const alertText = Color(0xFFFDA4B2);

  /// Pencil gray of the drawings on paper (thumbnails, file icons).
  static const paperInk = Color(0xFF8A8577);

  /// The outline that follows the pen over the page: light, with a dark
  /// one inside it, so it shows on any paper.
  static const hoverLight = Color(0xCCFFFFFF);
  static const hoverDark = Color(0xCC333333);

  /// Staff lines of the size preview in the stamp maker.
  static const staffSample = Color(0xFF8D8D93);

  /// Around the swatch that opens the color popup.
  static const rainbow = [
    Color(0xFFFF3B3B),
    Color(0xFFFFD23B),
    Color(0xFF4BE36B),
    Color(0xFF3BD6FF),
    Color(0xFF4B6BFF),
    Color(0xFFD23BFF),
    Color(0xFFFF3B3B),
  ];

  /// White at the given opacity. Only for the theme and for values that
  /// animate (a fade), where a role token doesn't fit.
  static Color white(double opacity) => Colors.white.withValues(alpha: opacity);
}
