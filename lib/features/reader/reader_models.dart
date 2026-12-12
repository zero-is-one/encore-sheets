import 'package:material_ui/material_ui.dart';

import '../../core/l10n/l10n.dart';
import '../../core/library/library.dart';
import '../../core/theme/encore_colors.dart';

/// Which toolbar popover is open.
/// [info] is the title dropdown (score, plus its setlist when reading one).
enum ReaderPop {
  scores,
  setlists,
  search,
  import,
  bookmarks,
  info,
  practice,
  tools,
}

/// Page paper tone (display options).
enum Paper {
  white(EncoreColors.paperWhite),
  sepia(EncoreColors.paperSepia),
  night(EncoreColors.paperNight);

  const Paper(this.color);
  final Color color;

  /// Filter applied to the rendered PDF page (null = untouched).
  ColorFilter? get filter => switch (matrix) {
    final m? => ColorFilter.matrix(m),
    null => null,
  };

  /// The colour matrix of [filter]: one constant list per tone, so it can
  /// key drawn pages. A matrix keeps transparent pixels transparent; a
  /// multiply blend mode would paint the paper colour over everything
  /// behind the page.
  List<double>? get matrix => switch (this) {
    // The most used tone costs nothing: the page shows as the PDF draws
    // it. (A tint to the off-white paper changed it by 1–3%, unseen.)
    Paper.white => null,
    // Warm the page and darken the ink slightly towards brown.
    Paper.sepia => const [
      0.95, 0, 0, 0, 0, //
      0, 0.9, 0, 0, 0,
      0, 0, 0.8, 0, 0,
      0, 0, 0, 1, 0,
    ],
    // Invert so the page becomes dark with light ink.
    Paper.night => const [
      -0.88, 0, 0, 0, 240, //
      0, -0.88, 0, 0, 240,
      0, 0, -0.88, 0, 242,
      0, 0, 0, 1, 0,
    ],
  };

  /// Text notes' colors on this paper: put through [matrix] like the
  /// page, so on night paper dark notes turn light and white fills dark,
  /// and on toned paper white takes the paper's tone. Null on white.
  Color Function(Color c)? get inkTone => _tones[this];

  static final _tones = <Paper, Color Function(Color c)>{
    for (final p in Paper.values)
      if (p.matrix case final m?) p: (c) => _through(m, c),
  };

  static Color _through(List<double> m, Color c) {
    double ch(int row) =>
        (m[row * 5] * c.r * 255 +
                m[row * 5 + 1] * c.g * 255 +
                m[row * 5 + 2] * c.b * 255 +
                m[row * 5 + 4])
            .clamp(0, 255) /
        255;
    return Color.from(alpha: c.a, red: ch(0), green: ch(1), blue: ch(2));
  }

  /// The PDF's white after [filter]: the page before it's drawn.
  Color get blank {
    final m = matrix;
    if (m == null) return Colors.white;
    int c(int row) =>
        (255 * (m[row * 5] + m[row * 5 + 1] + m[row * 5 + 2]) + m[row * 5 + 4])
            .round()
            .clamp(0, 255);
    return Color.fromARGB(255, c(0), c(1), c(2));
  }
}

/// Reader preferences shown in the settings card.
class ReaderPrefs {
  bool alwaysShowSeek = false;

  /// The tab bar shows even with only one tab open.
  bool alwaysShowTabs = false;
  bool autoHide = true;
  bool tapZones = true;
  bool swipe = true;

  /// Touch and hold the page for the display options.
  bool holdForDisplay = true;

  /// What a tap with two fingers at once does while reading. While
  /// annotating it finishes instead.
  FingerTapAction twoFingerTap = FingerTapAction.markup;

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

/// What a tap with several fingers at once does while reading.
enum FingerTapAction {
  markup,
  controls,
  metronome,
  autoscroll,
  nothing;

  String label(AppLocalizations l10n) => switch (this) {
    markup => l10n.readerZoneMarkup,
    controls => l10n.readerZoneControls,
    metronome => l10n.readerFingerMetronome,
    autoscroll => l10n.settingsActionAutoscroll,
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

/// How a page fits the screen: the whole page (Fit screen) or full width
/// (Fit width).
enum FitMode {
  page,
  width;

  String label(AppLocalizations l10n) => switch (this) {
    page => l10n.readerFitPage,
    width => l10n.readerFitWidth,
  };
}

/// How a score is read: one view choice on the Display card standing for
/// the [DisplayOptions] flags that only make sense on their own.
enum ViewMode {
  pages,
  twoUp,
  scroll,
  reflow;

  String label(AppLocalizations l10n) => switch (this) {
    pages => l10n.readerViewPages,
    twoUp => l10n.readerViewTwoUp,
    scroll => l10n.readerViewScroll,
    reflow => l10n.readerViewReflow,
  };
}

/// How auto-scroll moves in Scroll view: on smoothly, or a share of the
/// screen at a time with a pause between ("Each move" on the transport).
enum ScrollMove {
  smooth(null),
  quarter(0.25),
  half(0.5),
  threeQuarters(0.75),
  screen(1);

  const ScrollMove(this.fraction);

  /// The share of the screen one move goes; null for [smooth].
  final double? fraction;

  String label(AppLocalizations l10n) => switch (this) {
    smooth => l10n.autoscrollMoveSmooth,
    quarter => l10n.autoscrollMoveQuarter,
    half => l10n.autoscrollMoveHalf,
    threeQuarters => l10n.autoscrollMoveThreeQuarters,
    screen => l10n.autoscrollMoveScreen,
  };
}

/// Display options › Turn by, for a single page.
enum TurnBy {
  /// A turn shows the next page.
  page,

  /// A turn goes half a page, split exactly in two whatever the page's
  /// split line says.
  half,

  /// A turn goes to each page's split line, which shows and can be moved.
  splits,
}

/// The reader's display options (the Display card): one set, [shared] by
/// every score.
class DisplayOptions {
  bool twoUp = false;
  Paper paper = Paper.white;
  FitMode fit = FitMode.width;
  bool continuous = false;

  /// How a single page turns: whole, by halves (50/50, ignoring split
  /// lines), or at each page's split line. Scrolling pages also stop part-way
  /// down each page unless it is whole.
  TurnBy turnBy = TurnBy.page;

  /// Turns go part-way down a page ([turnBy] isn't whole pages).
  bool get halfTurns => turnBy != TurnBy.page;

  /// On stops at the split lines; off turns whole pages.
  set halfTurns(bool on) => turnBy = on ? TurnBy.splits : TurnBy.page;

  /// Reflow: the systems laid end to end in one horizontal line.
  bool reflow = false;

  /// Reflow's zoom, 1–3: 1 is the music's size on a page as wide as the
  /// screen's shorter side.
  double reflowZoom = 1.5;

  /// Reflow scrolls on by itself ([reflowSpeed]) instead of turning half a
  /// screen at a time.
  bool reflowScroll = false;

  /// Reflow's scroll speed: an index into `reflowSpeeds`.
  int reflowSpeed = 4;

  /// The view Reflow was entered from, for its Exit button.
  ViewMode reflowFrom = ViewMode.pages;

  /// Auto-advance: seconds per page when it turns pages (2–120), seconds
  /// per screen when it scrolls (5–60), and carrying on into the next
  /// setlist piece.
  int pageSeconds = 12;
  int scrollSeconds = 18;

  /// Auto-scroll in Scroll view: on smoothly, or in steps. The speed is
  /// still [scrollSeconds] a screen either way.
  ScrollMove scrollMove = ScrollMove.smooth;
  bool scrollNext = true;

  /// The view these flags add up to. Reflow wins over everything, then
  /// scrolling and two-up.
  ViewMode get view => reflow
      ? ViewMode.reflow
      : continuous
      ? ViewMode.scroll
      : twoUp
      ? ViewMode.twoUp
      : ViewMode.pages;

  /// Sets the flags for [mode], clearing the others.
  set view(ViewMode mode) {
    if (mode == ViewMode.reflow && !reflow) reflowFrom = view;
    twoUp = mode == ViewMode.twoUp;
    continuous = mode == ViewMode.scroll;
    reflow = mode == ViewMode.reflow;
  }

  DisplayOptions copy() => DisplayOptions()
    ..twoUp = twoUp
    ..paper = paper
    ..fit = fit
    ..continuous = continuous
    ..turnBy = turnBy
    ..reflow = reflow
    ..reflowZoom = reflowZoom
    ..reflowScroll = reflowScroll
    ..reflowSpeed = reflowSpeed
    ..reflowFrom = reflowFrom
    ..pageSeconds = pageSeconds
    ..scrollSeconds = scrollSeconds
    ..scrollMove = scrollMove
    ..scrollNext = scrollNext;

  /// The options of All Libraries, and of each library (by uid), saved
  /// with the preferences.
  static DisplayOptions everywhere = DisplayOptions();
  static final Map<String, DisplayOptions> byLibrary = {};

  /// The options every score uses in the current library: its own set,
  /// which starts as a copy of All Libraries'.
  static DisplayOptions get shared {
    final lib = Library.shared.current;
    return lib.isEmpty
        ? everywhere
        : byLibrary.putIfAbsent(lib, everywhere.copy);
  }

  static set shared(DisplayOptions options) {
    final lib = Library.shared.current;
    if (lib.isEmpty) {
      everywhere = options;
    } else {
      byLibrary[lib] = options;
    }
  }
}

/// What one reader is doing right now, never saved: performance mode, and
/// whether auto-advance is running.
class ReaderSession {
  /// Performance mode: only edge taps, swipes and pedals do anything.
  bool performing = false;

  /// Auto-advance is running.
  bool scrolling = false;
}

/// Where each score was left, for this run of the app.
abstract final class ReaderMemory {
  /// 0-based page each score (by id) was on when it was last closed.
  static final lastPage = <int, int>{};
}
