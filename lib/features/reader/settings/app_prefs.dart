import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import 'stylus_actions.dart';

/// Reader actions a key, pedal, MIDI message, touch or face gesture can be
/// bound to, in the order they're listed. Saved by name. Those of one
/// `ReaderActionGroup` stay side by side.
enum ReaderAction {
  next,
  previous,
  controls,
  markup,
  audio,
  autoscroll,
  metronome,
  openTuner,
  openTone,
  openMetronome,
  openAudio,
  openNotes,
  recordTake,
  openPiano,
  openSearch,
  openFind,
  openCrop,
  openButtons,
  openShare,
  openPresent,
  openEnsemble,
  nextTab,
  previousTab,
  newTab,
  closeTab,
  jumpOrTurn,
  nextLink,
  previousLink,
  nextButton,
  previousButton,
  pageTop,
  pageBottom,
  scoreStart,
  scoreEnd,
  nextScore,
  previousScore,
  display,
  faceGestures,
  pieceStart,
  pieceEnd,
  nextPiece,
  previousPiece;

  String label(AppLocalizations l10n) => switch (this) {
    next => l10n.settingsActionNext,
    previous => l10n.settingsActionPrevious,
    controls => l10n.settingsActionControls,
    markup => l10n.settingsActionMarkup,
    audio => l10n.settingsActionAudio,
    autoscroll => l10n.settingsActionAutoscroll,
    metronome => l10n.settingsActionMetronome,
    openTuner => l10n.practiceToolTuner,
    openTone => l10n.practiceToolTone,
    openMetronome => l10n.practiceToolMetronome,
    openAudio => l10n.practiceToolAudio,
    openNotes => l10n.practiceToolNotes,
    recordTake => l10n.audioRecordTake,
    openPiano => l10n.practiceToolPiano,
    openSearch => l10n.commonSearch,
    openFind => l10n.toolsFind,
    openCrop => l10n.toolsCrop,
    openButtons => l10n.toolsActionButtons,
    openShare => l10n.commonShare,
    openPresent => l10n.toolsPresent,
    openEnsemble => l10n.toolsEnsemble,
    nextTab => l10n.settingsActionNextTab,
    previousTab => l10n.settingsActionPreviousTab,
    newTab => l10n.tabsNew,
    closeTab => l10n.tabsClose,
    jumpOrTurn => l10n.settingsActionJumpOrTurn,
    nextLink => l10n.settingsActionNextLink,
    previousLink => l10n.settingsActionPreviousLink,
    nextButton => l10n.settingsActionNextButton,
    previousButton => l10n.settingsActionPreviousButton,
    pageTop => l10n.settingsActionPageTop,
    pageBottom => l10n.settingsActionPageBottom,
    scoreStart => l10n.settingsActionScoreStart,
    scoreEnd => l10n.settingsActionScoreEnd,
    pieceStart => l10n.readerPieceStart,
    pieceEnd => l10n.readerPieceEnd,
    nextPiece => l10n.marksActionNextPiece,
    previousPiece => l10n.marksActionPreviousPiece,
    nextScore => l10n.settingsActionNextScore,
    previousScore => l10n.settingsActionPreviousScore,
    display => l10n.settingsActionDisplay,
    faceGestures => l10n.settingsActionFaceGestures,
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
      LogicalKeyboardKey.enter,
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
    ReaderAction.pageTop: [LogicalKeyboardKey.home],
    ReaderAction.pageBottom: [LogicalKeyboardKey.end],
  };

  /// Restores saved bindings ([keys]: action name to key ids). An action
  /// newer than the save keeps its first-run keys, less any the save binds
  /// to something else (Home, say). A key Flutter doesn't know (some
  /// pedals send one) is kept by its id, as Flutter reports it.
  void applySaved(Map<String, Object?> saved) {
    final restored = {
      for (final a in ReaderAction.values)
        if (saved[a.name] case final List<Object?> ids)
          a: [
            for (final id in ids)
              LogicalKeyboardKey.findKeyByKeyId(id! as int) ??
                  LogicalKeyboardKey(id as int),
          ],
    };
    keys.addAll(restored);
    if (restored.isEmpty) return;
    final taken = {for (final k in restored.values) ...k};
    for (final a in ReaderAction.values) {
      if (!restored.containsKey(a)) keys[a]!.removeWhere(taken.contains);
    }
  }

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

  /// The action [key] runs.
  ReaderAction? actionFor(LogicalKeyboardKey key) {
    for (final MapEntry(key: action, value: list) in keys.entries) {
      if (list.contains(key)) return action;
    }
    return null;
  }

  /// Puts [saved] (a copy of [keys]) back.
  void restore(Map<ReaderAction, List<LogicalKeyboardKey>> saved) {
    for (final e in saved.entries) {
      keys[e.key] = [...e.value];
    }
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

/// Short name for a bound key: arrows as ←→↑↓, "PgDn", "Space", "F13", or
/// "Key 66" (its number) for one that has no name.
String keyName(LogicalKeyboardKey key, AppLocalizations l10n) => switch (key) {
  LogicalKeyboardKey.arrowRight => '→',
  LogicalKeyboardKey.arrowLeft => '←',
  LogicalKeyboardKey.arrowUp => '↑',
  LogicalKeyboardKey.arrowDown => '↓',
  LogicalKeyboardKey.pageDown => 'PgDn',
  LogicalKeyboardKey.pageUp => 'PgUp',
  LogicalKeyboardKey.space => 'Space',
  _ when _unnamed(key.keyLabel) => l10n.settingsKeyUnknown(
    '${key.keyId & LogicalKeyboardKey.valueMask}',
  ),
  _ => key.keyLabel,
};

/// Nothing to read: no label, a blank, or a control character.
bool _unnamed(String label) =>
    label.trim().isEmpty || LogicalKeyboardKey.isControlCharacter(label);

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

  /// Tilting the stylus over makes pen strokes wider and lighter.
  bool tilt = false;
  bool startOnTouch = true;
  bool returnOnLift = true;

  /// Seconds after lifting the stylus before reading resumes.
  int returnDelay = 3;

  /// What the stylus's side button does while it's held
  /// ([StylusAction.forButton]); null: nothing.
  StylusAction? button = StylusAction.eraser;

  /// What each Apple Pencil gesture does ([StylusAction.forPencil]); one
  /// that isn't here does nothing.
  final Map<PencilGesture, StylusAction> pencil = {
    for (final g in PencilGesture.values) g: StylusAction.ipadSetting,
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

/// The presets the app comes with, by [SettingsProfile.builtIn] id. Their
/// names and summaries come from the current language until renamed or
/// updated.
enum BuiltInProfile {
  concert('Concert', 'Controls hidden · no tap zones or swipes · pedals only'),
  practice(
    'Practice',
    'Controls stay · tap zones and swipes · screen stays on',
  ),
  teaching(
    'Teaching',
    'Two-finger tap to mark up · variable width · seek bar always shown',
  );

  const BuiltInProfile(this.legacyName, this.legacySummary);

  /// The English name and summary older versions saved with it, read as
  /// "not renamed" and "not updated".
  final String legacyName;
  final String legacySummary;

  String label(AppLocalizations l10n) => switch (this) {
    concert => l10n.settingsPresetConcert,
    practice => l10n.settingsPresetPractice,
    teaching => l10n.settingsPresetTeaching,
  };

  String summary(AppLocalizations l10n) => switch (this) {
    concert => l10n.settingsPresetConcertSummary,
    practice => l10n.settingsPresetPracticeSummary,
    teaching => l10n.settingsPresetTeachingSummary,
  };
}

/// A named set of reader and drawing settings (Concert, Practice…).
class SettingsProfile {
  SettingsProfile(
    this.name,
    this.summary, {
    Map<String, Object?>? settings,
    this.builtIn,
  }) : settings = settings ?? {};

  /// The name the user gave it; empty for a built-in preset that keeps
  /// its own ([nameIn]).
  String name;

  /// What it sets, in a line ('Perform on · paper sepia · no tap zones'),
  /// written when it was saved or updated; empty for a built-in preset
  /// that still sets what it came with ([summaryIn]).
  String summary;

  /// The preset it came with the app as; null for one the user saved.
  final BuiltInProfile? builtIn;

  /// Its name in [l10n]'s language unless the user renamed it.
  String nameIn(AppLocalizations l10n) =>
      name.isNotEmpty ? name : builtIn?.label(l10n) ?? '';

  /// What it sets, in [l10n]'s language unless it was updated.
  String summaryIn(AppLocalizations l10n) =>
      summary.isNotEmpty ? summary : builtIn?.summary(l10n) ?? '';

  /// Tells it apart when saved as the active preset: its name, or the
  /// built-in id while it keeps its own name.
  String get key => name.isNotEmpty ? name : '@${builtIn?.name ?? ''}';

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
      '',
      '',
      builtIn: BuiltInProfile.concert,
      settings: {
        'reader': {'autoHide': true, 'tapZones': false, 'swipe': false},
        'general': {'autoLock': false},
      },
    ),
    SettingsProfile(
      '',
      '',
      builtIn: BuiltInProfile.practice,
      settings: {
        'reader': {'autoHide': false, 'tapZones': true, 'swipe': true},
        'general': {'autoLock': false},
      },
    ),
    SettingsProfile(
      '',
      '',
      builtIn: BuiltInProfile.teaching,
      settings: {
        'reader': {'twoFingerTap': 'markup', 'alwaysShowSeek': true},
        'general': {'variableWidth': 'medium'},
      },
    ),
  ];
  SettingsProfile? active;

  void update(VoidCallback change) {
    change();
    notifyListeners();
  }
}
