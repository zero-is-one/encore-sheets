import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';

/// Reader actions a key, pedal or MIDI message can be bound to.
enum ReaderAction {
  next,
  previous,
  controls,
  markup,
  audio,
  autoscroll,
  metronome,
  jumpOrTurn,
  nextLink,
  previousLink,
  nextButton,
  previousButton,
  scoreStart,
  scoreEnd;

  String label(AppLocalizations l10n) => switch (this) {
    next => l10n.settingsActionNext,
    previous => l10n.settingsActionPrevious,
    controls => l10n.settingsActionControls,
    markup => l10n.settingsActionMarkup,
    audio => l10n.settingsActionAudio,
    autoscroll => l10n.settingsActionAutoscroll,
    metronome => l10n.settingsActionMetronome,
    jumpOrTurn => l10n.settingsActionJumpOrTurn,
    nextLink => l10n.settingsActionNextLink,
    previousLink => l10n.settingsActionPreviousLink,
    nextButton => l10n.settingsActionNextButton,
    previousButton => l10n.settingsActionPreviousButton,
    scoreStart => l10n.settingsActionScoreStart,
    scoreEnd => l10n.settingsActionScoreEnd,
  };
}

/// Keys (pedals send keys too) bound to each [ReaderAction]. App-wide, for
/// saved with the preferences (`PrefsStore`).
class InputBindings extends ChangeNotifier {
  static final shared = InputBindings();

  final Map<ReaderAction, List<LogicalKeyboardKey>> keys = {
    ReaderAction.next: [
      LogicalKeyboardKey.arrowRight,
      LogicalKeyboardKey.arrowDown,
      LogicalKeyboardKey.pageDown,
      LogicalKeyboardKey.space,
    ],
    ReaderAction.previous: [
      LogicalKeyboardKey.arrowLeft,
      LogicalKeyboardKey.arrowUp,
      LogicalKeyboardKey.pageUp,
    ],
    ReaderAction.controls: [],
    ReaderAction.markup: [],
    ReaderAction.audio: [],
    ReaderAction.autoscroll: [],
    for (final a in ReaderAction.values.skip(6)) a: [],
  };

  /// Binds [key] to [action], taking it away from any other action.
  void bind(ReaderAction action, LogicalKeyboardKey key) {
    for (final list in keys.values) {
      list.remove(key);
    }
    keys[action]!.add(key);
    notifyListeners();
  }

  void unbind(ReaderAction action, LogicalKeyboardKey key) {
    keys[action]!.remove(key);
    notifyListeners();
  }

  /// Back to the first-run bindings.
  void restoreDefaults() {
    for (final e in InputBindings().keys.entries) {
      keys[e.key] = [...e.value];
    }
    notifyListeners();
  }
}

/// Short name for a bound key: arrows as ←→↑↓, "PgDn", "Space", "F13".
String keyName(LogicalKeyboardKey key) => switch (key) {
  LogicalKeyboardKey.arrowRight => '→',
  LogicalKeyboardKey.arrowLeft => '←',
  LogicalKeyboardKey.arrowUp => '↑',
  LogicalKeyboardKey.arrowDown => '↓',
  LogicalKeyboardKey.pageDown => 'PgDn',
  LogicalKeyboardKey.pageUp => 'PgUp',
  LogicalKeyboardKey.space => 'Space',
  _ => key.keyLabel.isEmpty ? (key.debugName ?? '?') : key.keyLabel,
};

/// How face gestures turn pages.
enum FaceMode {
  head,
  wink,
  mouth;

  String label(AppLocalizations l10n) => switch (this) {
    head => l10n.settingsFaceModeHead,
    wink => l10n.settingsFaceModeWink,
    mouth => l10n.settingsFaceModeMouth,
  };
}

/// Hands-free page turns with the front camera (run by `FaceTurner`).
class FaceTurns extends ChangeNotifier {
  static final shared = FaceTurns();

  bool on = false;
  FaceMode mode = FaceMode.head;

  /// How strong a gesture must be, 0–1.
  double threshold = 0.5;

  /// Swap which side turns forward.
  bool reverse = false;

  void update(VoidCallback change) {
    change();
    notifyListeners();
  }
}

/// What a shared-device passcode locks.
enum Restriction {
  annotations,
  importShare,
  connections;

  String label(AppLocalizations l10n) => switch (this) {
    annotations => l10n.settingsRestrictionAnnotations,
    importShare => l10n.settingsRestrictionImportShare,
    connections => l10n.settingsRestrictionConnections,
  };
}

/// Passcode locks for a shared school or orchestra tablet.
class Restrictions extends ChangeNotifier {
  static final shared = Restrictions();

  String? passcode;
  final Set<Restriction> locked = {};

  bool get any => passcode != null && locked.isNotEmpty;
  bool locks(Restriction r) => passcode != null && locked.contains(r);

  void update(VoidCallback change) {
    change();
    notifyListeners();
  }
}

/// Stylus and finger behaviour while marking up.
class StylusPrefs extends ChangeNotifier {
  static final shared = StylusPrefs();

  bool pressure = true;

  /// Tilting the stylus over makes pen strokes wider and lighter.
  bool tilt = false;
  bool startOnTouch = true;
  bool returnOnLift = true;

  /// Seconds after lifting the stylus before reading resumes.
  int returnDelay = 3;

  /// What the stylus's side button does: one of [buttons] (saved as is;
  /// shown through [buttonLabel]).
  String button = 'Eraser';

  static const buttons = ['Eraser', 'Highlighter', 'Undo', 'Off'];

  /// The side button choice [value] in the current language.
  static String buttonLabel(AppLocalizations l10n, String value) =>
      switch (value) {
        'Eraser' => l10n.settingsStylusButtonEraser,
        'Highlighter' => l10n.settingsStylusButtonHighlighter,
        'Undo' => l10n.settingsStylusButtonUndo,
        'Off' => l10n.commonOff,
        _ => value,
      };
  bool fingerDraws = false;

  /// Writes with the left hand: the stamp magnifier opens to the right of
  /// the finger, where the hand doesn't cover it.
  bool leftHanded = false;

  void update(VoidCallback change) {
    change();
    notifyListeners();
  }
}

/// App language: 'Device' follows the system.
final appLanguage = ValueNotifier<String>('Device');

/// A named set of reader and drawing settings (Concert, Practice…).
class SettingsProfile {
  SettingsProfile(this.name, this.summary, {Map<String, Object?>? settings})
    : settings = settings ?? {};

  String name;

  /// What it sets, in a line ('Perform on · paper sepia · no tap zones').
  String summary;

  /// The settings it applies: `reader`, `general` and `stylus` maps (see
  /// `PrefsStore`), each holding only the values it sets.
  Map<String, Object?> settings;
}

/// Saved profiles and the one applied last (`ProfileActions` applies and
/// captures them).
class Profiles extends ChangeNotifier {
  static final shared = Profiles();

  final List<SettingsProfile> items = [
    SettingsProfile(
      'Concert',
      'Controls hidden · no tap zones or swipes · pedals only',
      settings: {
        'reader': {'autoHide': true, 'tapZones': false, 'swipe': false},
        'general': {'autoLock': false},
      },
    ),
    SettingsProfile(
      'Practice',
      'Controls stay · tap zones and swipes · screen stays on',
      settings: {
        'reader': {'autoHide': false, 'tapZones': true, 'swipe': true},
        'general': {'autoLock': false},
      },
    ),
    SettingsProfile(
      'Teaching',
      'Two-finger tap to mark up · stylus pressure · seek bar always shown',
      settings: {
        'reader': {'twoFingerTap': 'markup', 'alwaysShowSeek': true},
        'stylus': {'pressure': true},
      },
    ),
  ];
  SettingsProfile? active;

  void update(VoidCallback change) {
    change();
    notifyListeners();
  }
}
