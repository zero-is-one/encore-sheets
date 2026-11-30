import 'package:material_ui/material_ui.dart';

import '../../core/theme/encore_colors.dart';

/// Which toolbar popover is open.
/// [info] is the title dropdown (score, plus its setlist when reading one).
enum ReaderPop { scores, setlists, bookmarks, info, practice, tools }

/// Page paper tone (display options).
enum Paper {
  white(EncoreColors.paperWhite),
  sepia(EncoreColors.paperSepia),
  night(EncoreColors.paperNight);

  const Paper(this.color);
  final Color color;

  /// Filter applied to the rendered PDF page (null = untouched).
  ColorFilter? get filter => switch (this) {
    // Tint the PDF's pure white to the reader's off-white paper (#FDFCF8).
    // A matrix keeps transparent pixels transparent; a multiply blend mode
    // would paint the paper colour over everything behind the page.
    Paper.white => const ColorFilter.matrix([
      0.992, 0, 0, 0, 0, //
      0, 0.988, 0, 0, 0,
      0, 0, 0.973, 0, 0,
      0, 0, 0, 1, 0,
    ]),
    // Warm the page and darken the ink slightly towards brown.
    Paper.sepia => const ColorFilter.matrix([
      0.95, 0, 0, 0, 0, //
      0, 0.9, 0, 0, 0,
      0, 0, 0.8, 0, 0,
      0, 0, 0, 1, 0,
    ]),
    // Invert so the page becomes dark with light ink.
    Paper.night => const ColorFilter.matrix([
      -0.88, 0, 0, 0, 240, //
      0, -0.88, 0, 0, 240,
      0, 0, -0.88, 0, 242,
      0, 0, 0, 1, 0,
    ]),
  };
}

/// Reader preferences shown in the settings card.
class ReaderPrefs {
  bool alwaysShowSeek = false;
  bool autoHide = true;
  bool pagePill = true;
  bool tapZones = true;
  bool swipe = true;
  bool holdToAnnotate = true;
}

/// First-run hints shared by every reader, for this run of the app.
abstract final class ReaderOnboarding {
  /// The gesture guide has been shown and closed.
  static bool gestureGuideSeen = false;
}

/// Asset used while the reader is being built.
const testScoreAsset = 'assets/test_scores/minuet_in_g.pdf';

/// Dims the page to [brightness] (1 = unchanged), leaving alpha alone.
ColorFilter brightnessFilter(double brightness) => ColorFilter.matrix([
  brightness, 0, 0, 0, 0, //
  0, brightness, 0, 0, 0,
  0, 0, brightness, 0, 0,
  0, 0, 0, 1, 0,
]);
