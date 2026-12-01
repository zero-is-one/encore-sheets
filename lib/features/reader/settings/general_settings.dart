import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import 'app_icon/app_icon_choice.dart';

/// How pages change on a turn.
enum PageTransition {
  off,
  slide,
  fade,
  curl;

  String label(AppLocalizations l10n) => switch (this) {
    off => l10n.commonOff,
    slide => l10n.settingsTransitionSlide,
    fade => l10n.settingsTransitionFade,
    curl => l10n.settingsTransitionCurl,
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

/// Where a page that doesn't fill the screen's height sits.
enum PageAlign {
  top(-1),
  centre(0),
  bottom(1);

  const PageAlign(this.y);

  /// As an [Alignment] y.
  final double y;

  String label(AppLocalizations l10n) => switch (this) {
    top => l10n.settingsAlignTop,
    centre => l10n.settingsAlignCentre,
    bottom => l10n.settingsAlignBottom,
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
}

/// Which fields the library search looks in.
enum SearchField {
  title,
  composer,
  genre,
  tags,
  labels,
  reference;

  String label(AppLocalizations l10n) => switch (this) {
    title => l10n.settingsSearchFieldTitle,
    composer => l10n.settingsSearchFieldComposer,
    genre => l10n.settingsSearchFieldGenre,
    tags => l10n.settingsSearchFieldTags,
    labels => l10n.settingsSearchFieldLabels,
    reference => l10n.settingsSearchFieldReference,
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

  /// Leave two-up when marking up, so the page is drawn larger.
  bool exitTwoUpToAnnotate = false;

  /// Bigger text and controls.
  bool largeText = false;
  bool reduceMotion = false;

  PageTransition transition = PageTransition.slide;
  FlipScores flip = FlipScores.setlists;
  PageAdvance advance = PageAdvance.visible;
  PageAlign align = PageAlign.centre;

  /// Pinching can shrink a page below the size that fits the screen.
  bool zoomOut = false;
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
    exitTwoUpToAnnotate = false;
    largeText = false;
    reduceMotion = false;
    transition = PageTransition.slide;
    flip = FlipScores.setlists;
    advance = PageAdvance.visible;
    align = PageAlign.centre;
    zoomOut = false;
    variableWidth = VariableWidth.medium;
    stage = 0;
    searchIn
      ..clear()
      ..addAll(SearchField.values);
  });

  Map<String, Object?> toJson() => {
    'autoLock': autoLock,
    'showStatusBar': statusBar,
    'exitTwoUp': exitTwoUpToAnnotate,
    'largeText': largeText,
    'reduceMotion': reduceMotion,
    'transition': transition.name,
    'flip': flip.name,
    'advance': advance.name,
    'align': align.name,
    'zoomOut': zoomOut,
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
    exitTwoUpToAnnotate = j['exitTwoUp'] as bool? ?? exitTwoUpToAnnotate;
    largeText = j['largeText'] as bool? ?? largeText;
    reduceMotion = j['reduceMotion'] as bool? ?? reduceMotion;
    transition = pick(PageTransition.values, j['transition'], transition);
    flip = pick(FlipScores.values, j['flip'], flip);
    appIcon = pick(AppIconChoice.values, j['appIcon'], appIcon);
    advance = pick(PageAdvance.values, j['advance'], advance);
    align = pick(PageAlign.values, j['align'], align);
    zoomOut = j['zoomOut'] as bool? ?? zoomOut;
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
