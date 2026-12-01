import 'package:material_ui/material_ui.dart';

import '../../core/l10n/l10n.dart';
import '../../core/theme/encore_colors.dart';

/// Which toolbar popover is open.
/// [info] is the title dropdown (score, plus its setlist when reading one).
enum ReaderPop { scores, setlists, import, bookmarks, info, practice, tools }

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
  bool tapZones = true;
  bool swipe = true;
  bool holdToAnnotate = true;

  /// What tapping the left and right edges does.
  ZoneAction left = ZoneAction.previous;
  ZoneAction right = ZoneAction.next;

  /// The centre always shows and hides the controls, so whatever the edges
  /// are set to, there's a tap that brings the toolbar (and Settings) back.
  ZoneAction get centre => ZoneAction.controls;

  /// Where the centre zone starts and ends, as fractions of the width.
  double leftEdge = 0.25;
  double rightEdge = 0.75;

  /// Top corners act as shortcuts while the controls are hidden.
  bool corners = false;
  CornerAction topLeft = CornerAction.scores;
  CornerAction topRight = CornerAction.lastTool;

  /// Shared by every reader, so settings survive moving between scores.
  static final shared = ReaderPrefs();
}

/// What a tap zone of the page does.
enum ZoneAction {
  previous,
  next,
  controls,
  markup,
  nothing;

  String label(AppLocalizations l10n) => switch (this) {
    previous => l10n.readerZonePrevious,
    next => l10n.readerZoneNext,
    controls => l10n.readerZoneControls,
    markup => l10n.readerZoneMarkup,
    nothing => l10n.readerZoneNothing,
  };
}

/// What a top corner does while the controls are hidden.
enum CornerAction {
  nothing,
  scores,
  lastTool;

  String label(AppLocalizations l10n) => switch (this) {
    nothing => l10n.readerCornerNothing,
    scores => l10n.readerCornerScores,
    lastTool => l10n.readerCornerLastTool,
  };
}

/// First-run hints shared by every reader, for this run of the app.
abstract final class ReaderOnboarding {
  /// The gesture guide has been shown and closed.
  static bool gestureGuideSeen = false;
}

/// How a page fits the screen: whole page, full width, the best of the
/// two for the orientation (width in landscape single page), full height
/// (pan to see the sides), or stretched to fill the screen.
enum FitMode {
  page,
  width,
  best,
  height,
  stretch;

  String label(AppLocalizations l10n) => switch (this) {
    page => l10n.readerFitPage,
    width => l10n.readerFitWidth,
    best => l10n.readerFitBest,
    height => l10n.readerFitHeight,
    stretch => l10n.readerFitStretch,
  };
}

/// How a score is read: one view choice on the Display card standing for
/// the [DisplayOptions] flags that only make sense on their own.
enum ViewMode {
  pages,
  twoUp,
  scroll,
  halfPage,
  reflow;

  String label(AppLocalizations l10n) => switch (this) {
    pages => l10n.readerViewPages,
    twoUp => l10n.readerViewTwoUp,
    scroll => l10n.readerViewScroll,
    halfPage => l10n.readerViewHalfPage,
    reflow => l10n.readerViewReflow,
  };
}

/// The reader's display options (the Display card), per reader. With
/// [remember] they're kept for the score ([remembered]) and come back the
/// next time it opens.
class DisplayOptions {
  bool twoUp = false;
  bool halfPage = false;
  Paper paper = Paper.white;
  FitMode fit = FitMode.best;
  bool continuous = false;

  /// Scrolling turns stop at each page's split line too.
  bool halfTurns = false;

  /// Kept for this score; off, the score follows [defaults].
  bool remember = false;

  /// Performance mode: only edge taps, swipes and pedals do anything.
  bool performing = false;

  /// Reflow systems: each system on its own, enlarged, in one strip.
  bool reflow = false;

  /// Auto-advance: seconds per page when it turns pages (2–120), seconds
  /// per screen when it scrolls (5–60), carrying on into the next setlist
  /// piece, and whether it's running now.
  int pageSeconds = 12;
  int scrollSeconds = 18;
  bool scrollNext = true;
  bool scrolling = false;

  /// The view these flags add up to. Reflow wins over everything, then
  /// half-page turns, scrolling and two-up.
  ViewMode get view => reflow
      ? ViewMode.reflow
      : halfPage
      ? ViewMode.halfPage
      : continuous
      ? ViewMode.scroll
      : twoUp
      ? ViewMode.twoUp
      : ViewMode.pages;

  /// Sets the flags for [mode], clearing the others. Half-page turns need
  /// a whole page on screen, so they also fit the page.
  set view(ViewMode mode) {
    twoUp = mode == ViewMode.twoUp;
    continuous = mode == ViewMode.scroll;
    halfPage = mode == ViewMode.halfPage;
    reflow = mode == ViewMode.reflow;
    if (halfPage) fit = FitMode.page;
  }

  DisplayOptions copy() => DisplayOptions()
    ..twoUp = twoUp
    ..halfPage = halfPage
    ..paper = paper
    ..fit = fit
    ..continuous = continuous
    ..halfTurns = halfTurns
    ..remember = remember
    ..reflow = reflow
    ..pageSeconds = pageSeconds
    ..scrollSeconds = scrollSeconds
    ..scrollNext = scrollNext;

  /// Options kept per score id, saved with the preferences.
  static final remembered = <int, DisplayOptions>{};

  /// What every score without its own options uses (Display card with
  /// "Remember for this score" off, or Apply to all scores).
  static DisplayOptions defaults = DisplayOptions();
}

/// Where each score was left, for this run of the app.
abstract final class ReaderMemory {
  /// 0-based page each score (by id) was on when it was last closed.
  static final lastPage = <int, int>{};
}
