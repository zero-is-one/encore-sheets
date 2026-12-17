import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import 'app_icon/app_icon_choice.dart';

/// How pages change on a turn.
enum PageTransition {
  slide,
  fade,
  curl,
  off;

  String label(AppLocalizations l10n) => switch (this) {
    slide => l10n.settingsTransitionSlide,
    fade => l10n.settingsTransitionFade,
    curl => l10n.settingsTransitionCurl,
    off => l10n.commonOff,
  };

  /// A line under its name in the menu.
  String hint(AppLocalizations l10n) => switch (this) {
    slide => l10n.settingsTransitionSlideHint,
    fade => l10n.settingsTransitionFadeHint,
    curl => l10n.settingsTransitionCurlHint,
    off => l10n.settingsTransitionOffHint,
  };
}

/// Where a turn past the last page (or before the first) goes.
enum FlipScores {
  setlists,
  library,
  off;

  String label(AppLocalizations l10n) => switch (this) {
    setlists => l10n.settingsFlipSetlists,
    library => l10n.settingsFlipLibrary,
    off => l10n.commonOff,
  };

  /// A line under its name in the menu.
  String hint(AppLocalizations l10n) => switch (this) {
    setlists => l10n.settingsFlipSetlistsHint,
    library => l10n.settingsFlipLibraryHint,
    off => l10n.settingsFlipOffHint,
  };
}

/// Where a page sits when it leaves room above and below it (Settings ›
/// Display › Page alignment).
enum PageAlign {
  center,
  top,
  bottom;

  String label(AppLocalizations l10n) => switch (this) {
    center => l10n.settingsAlignCenter,
    top => l10n.settingsAlignTop,
    bottom => l10n.settingsAlignBottom,
  };

  /// Centred across, at the top, middle or bottom.
  Alignment get alignment => switch (this) {
    center => Alignment.center,
    top => Alignment.topCenter,
    bottom => Alignment.bottomCenter,
  };

  /// The same for pages side by side (two pages).
  CrossAxisAlignment get cross => switch (this) {
    center => CrossAxisAlignment.center,
    top => CrossAxisAlignment.start,
    bottom => CrossAxisAlignment.end,
  };
}

/// How far one turn moves in two-up (the Display card's Turn by): both
/// pages, one page, or one side at a time.
enum PageAdvance {
  visible,
  single,
  alternate;

  String label(AppLocalizations l10n) => switch (this) {
    visible => l10n.displayTurnBothPages,
    single => l10n.settingsAdvanceSingle,
    alternate => l10n.settingsAdvanceAlternate,
  };
}

/// How far Next and Previous move when the music runs past the screen
/// (Scroll view, or a page taller than the screen): to the next line of
/// music, or a share of the screen. [most] is the step there always was.
enum ScrollStep {
  line(null),
  quarter(0.25),
  half(0.5),
  most(0.7),
  screen(1);

  const ScrollStep(this.fraction);

  /// The share of the screen a step moves; null for [line].
  final double? fraction;

  /// Its name in Settings and the Display card's step menu.
  String label(AppLocalizations l10n) => switch (this) {
    line => l10n.scrollStepLine,
    quarter => l10n.scrollStepQuarter,
    half => l10n.scrollStepHalf,
    most => l10n.scrollStepMost,
    screen => l10n.scrollStepScreen,
  };

  /// Its short name, on the Display card's Turn by button.
  String short(AppLocalizations l10n) => switch (this) {
    line => l10n.scrollStepLine,
    quarter => l10n.displayStepQuarter,
    half => l10n.displayStepHalf,
    most => l10n.displayStepMost,
    screen => l10n.displayTurnWholeScreen,
  };

  /// A line under [label] in the step menu; null when it needs none.
  String? hint(AppLocalizations l10n) => switch (this) {
    line => l10n.scrollStepLineHint,
    most => l10n.scrollStepMostHint,
    screen => l10n.scrollStepScreenHint,
    _ => null,
  };
}

/// How much pen pressure changes the line width.
enum VariableWidth {
  low(0.35),
  medium(0.6),
  high(0.9),
  off(0);

  const VariableWidth(this.amount);

  /// 0: constant width; towards 1: thin at light pressure.
  final double amount;

  String label(AppLocalizations l10n) => switch (this) {
    low => l10n.settingsVariableWidthLow,
    medium => l10n.settingsVariableWidthMedium,
    high => l10n.settingsVariableWidthHigh,
    off => l10n.commonOff,
  };

  /// A line under its name in the menu.
  String hint(AppLocalizations l10n) => switch (this) {
    low => l10n.settingsVariableWidthLowHint,
    medium => l10n.settingsVariableWidthMediumHint,
    high => l10n.settingsVariableWidthHighHint,
    off => l10n.settingsVariableWidthOffHint,
  };
}

/// Which fields the library search looks in.
enum SearchField {
  title,
  composer,
  genre,
  tags;

  String label(AppLocalizations l10n) => switch (this) {
    title => l10n.settingsSearchFieldTitle,
    composer => l10n.settingsSearchFieldComposer,
    genre => l10n.settingsSearchFieldGenre,
    tags => l10n.settingsSearchFieldTags,
  };
}

/// The name of reader background [index] of [EncoreColors.stages].
String stageName(AppLocalizations l10n, int index) => switch (index) {
  0 => l10n.settingsThemeGraphite,
  1 => l10n.settingsThemeBlack,
  2 => l10n.settingsThemeWarm,
  3 => l10n.settingsThemeSlate,
  _ => EncoreColors.stages[index].name,
};

/// App-wide settings from the Settings card that aren't reader gestures:
/// shared by every screen, saved with the other preferences.
class GeneralSettings extends ChangeNotifier {
  static final shared = GeneralSettings();

  /// Let the screen sleep while reading (off keeps it awake).
  bool autoLock = false;

  /// Off: the app covers the status bar (clock, battery) where it can.
  bool statusBar = false;

  /// Bigger text and controls.
  bool largeText = false;

  /// Brighter secondary text and lines (also on when the system asks).
  bool highContrast = false;
  bool reduceMotion = false;

  PageTransition transition = PageTransition.slide;
  FlipScores flip = FlipScores.setlists;

  /// Pinching can shrink a page below the size that fits the screen.
  bool zoomOut = false;

  /// Where a page sits when it doesn't fill the screen's height.
  PageAlign pageAlign = PageAlign.center;
  VariableWidth variableWidth = VariableWidth.medium;
  final Set<SearchField> searchIn = {...SearchField.values};

  /// Reader background: an index into [EncoreColors.stages].
  int stage = 0;

  /// The home-screen icon picked in Settings › More › App icon. Reset
  /// leaves it: the launcher keeps whatever icon was set.
  AppIconChoice appIcon = AppIconChoice.standard;

  /// Shows or hides the system bars for [statusBar]. Hidden, the app
  /// covers the clock and battery (and the navigation bar) wherever the
  /// platform allows; a swipe from the edge brings them back for a moment.
  /// Shown, the reader keeps only the status bar.
  void applySystemBars({bool reading = false}) {
    unawaited(
      !statusBar
          ? SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky)
          : reading
          ? SystemChrome.setEnabledSystemUIMode(
              SystemUiMode.manual,
              overlays: [SystemUiOverlay.top],
            )
          : SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge),
    );
  }

  /// The app's MediaQuery with these settings folded in: Larger text
  /// scales text by 15%; Higher contrast and Reduce motion turn on
  /// [MediaQueryData.highContrast] and [MediaQueryData.disableAnimations]
  /// as the system settings would.
  MediaQueryData applyTo(MediaQueryData media) => media.copyWith(
    textScaler: largeText
        ? TextScaler.linear(media.textScaler.scale(1) * 1.15)
        : media.textScaler,
    highContrast: media.highContrast || highContrast,
    disableAnimations: media.disableAnimations || reduceMotion,
  );

  void update(VoidCallback change) {
    change();
    EncoreColors.stage = EncoreColors
        .stages[stage.clamp(0, EncoreColors.stages.length - 1)]
        .color;
    notifyListeners();
  }

  /// Puts every setting back as it was on first run.
  void reset() => update(() {
    autoLock = false;
    statusBar = false;
    largeText = false;
    highContrast = false;
    reduceMotion = false;
    transition = PageTransition.slide;
    flip = FlipScores.setlists;
    zoomOut = false;
    pageAlign = PageAlign.center;
    variableWidth = VariableWidth.medium;
    stage = 0;
    searchIn
      ..clear()
      ..addAll(SearchField.values);
  });

  Map<String, Object?> toJson() => {
    'autoLock': autoLock,
    'showStatusBar': statusBar,
    'largeText': largeText,
    'highContrast': highContrast,
    'reduceMotion': reduceMotion,
    'transition': transition.name,
    'flip': flip.name,
    'zoomOut': zoomOut,
    'pageAlign': pageAlign.name,
    'variableWidth': variableWidth.name,
    'searchIn': [for (final f in searchIn) f.name],
    'stage': stage,
    'appIcon': appIcon.name,
  };

  void fromJson(Map<String, Object?> j) {
    stage = j['stage'] as int? ?? stage;
    EncoreColors.stage = EncoreColors
        .stages[stage.clamp(0, EncoreColors.stages.length - 1)]
        .color;
    T pick<T extends Enum>(List<T> values, Object? name, T fallback) =>
        values.asNameMap()[name] ?? fallback;
    autoLock = j['autoLock'] as bool? ?? autoLock;
    // A new key: the old one defaulted to showing it.
    statusBar = j['showStatusBar'] as bool? ?? statusBar;
    largeText = j['largeText'] as bool? ?? largeText;
    highContrast = j['highContrast'] as bool? ?? highContrast;
    reduceMotion = j['reduceMotion'] as bool? ?? reduceMotion;
    transition = pick(PageTransition.values, j['transition'], transition);
    flip = pick(FlipScores.values, j['flip'], flip);
    appIcon = pick(AppIconChoice.values, j['appIcon'], appIcon);
    zoomOut = j['zoomOut'] as bool? ?? zoomOut;
    pageAlign = pick(PageAlign.values, j['pageAlign'], pageAlign);
    variableWidth = pick(
      VariableWidth.values,
      j['variableWidth'],
      variableWidth,
    );
    if (j['searchIn'] case final List<Object?> list) {
      searchIn
        ..clear()
        ..addAll([for (final n in list) ?SearchField.values.asNameMap()[n]]);
    }
  }
}
