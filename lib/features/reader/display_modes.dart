import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/l10n/l10n.dart';
import 'reader_models.dart';
import 'settings/prefs_json.dart';

/// When a display mode turns on by itself.
enum ModeWhen {
  /// The screen (or window) is taller than it is wide.
  portrait,

  /// The screen is wider than it is tall.
  landscape,

  /// A big window on a computer ([ModeSituation.big]). Never on a tablet,
  /// however large ([available]).
  bigScreen,

  /// A setlist is being played.
  setlist,

  /// Never by itself: only when picked from the Display card.
  manual;

  /// The name of the built-in mode with this When (setlist and manual have
  /// none: they're the user's own).
  String title(AppLocalizations l10n) => switch (this) {
    portrait => l10n.displayModePortrait,
    landscape => l10n.displayModeLandscape,
    bigScreen => l10n.displayModeBigScreen,
    setlist || manual => '',
  };

  /// The choice in a mode's When menu, and its summary in Settings.
  String label(AppLocalizations l10n) => switch (this) {
    portrait => l10n.displayWhenPortrait,
    landscape => l10n.displayWhenLandscape,
    bigScreen => l10n.displayWhenBigScreen,
    setlist => l10n.displayWhenSetlist,
    manual => l10n.displayWhenManual,
  };

  /// Why Automatic turned on a mode with this When, under its name on the
  /// card. It never turns on a [manual] one.
  String reason(AppLocalizations l10n) => switch (this) {
    portrait => l10n.displayAutomaticOnPortrait,
    landscape => l10n.displayAutomaticOnLandscape,
    bigScreen => l10n.displayAutomaticOnBigScreen,
    setlist => l10n.displayAutomaticOnSetlist,
    manual => l10n.displayAutomaticOff,
  };

  /// When Automatic uses a mode with this When, in the card's mode menu.
  String automaticUse(AppLocalizations l10n) => switch (this) {
    portrait => l10n.displayAutomaticUsesPortrait,
    landscape => l10n.displayAutomaticUsesLandscape,
    bigScreen => l10n.displayAutomaticUsesBigScreen,
    setlist => l10n.displayAutomaticUsesSetlist,
    manual => l10n.displayAutomaticUsesNever,
  };

  /// This device can have it: a tablet is only ever portrait or landscape.
  bool get available => switch (this) {
    bigScreen =>
      defaultTargetPlatform != TargetPlatform.android &&
          defaultTargetPlatform != TargetPlatform.iOS,
    _ => true,
  };

  bool matches(ModeSituation s) => switch (this) {
    portrait => !s.landscape,
    landscape => s.landscape,
    bigScreen => available && s.big,
    setlist => s.inSetlist,
    manual => false,
  };
}

/// Where the reader is: the size of its window, and whether it's playing
/// a setlist.
@immutable
class ModeSituation {
  const ModeSituation(this.size, {this.inSetlist = false});

  /// The app's window now (each score window is its own).
  factory ModeSituation.now({bool inSetlist = false}) {
    final view = WidgetsBinding.instance.platformDispatcher.implicitView;
    final size = view == null
        ? const Size(1024, 768)
        : view.physicalSize / view.devicePixelRatio;
    return ModeSituation(size, inSetlist: inSetlist);
  }

  /// The smallest window that counts as a big screen on a computer. Large
  /// tablets reach it too, so [ModeWhen.available] rules those out.
  static const bigScreen = Size(1400, 800);

  final Size size;
  final bool inSetlist;

  /// Wider than tall; a square window counts as landscape.
  bool get landscape => size.width >= size.height;

  bool get big =>
      size.width >= bigScreen.width && size.height >= bigScreen.height;
}

/// One display mode: a name, when it turns on, and the view, fit and turn
/// options it holds (the rest of [options] isn't used).
class DisplayMode {
  DisplayMode({
    required this.uid,
    required this.when,
    this.name = '',
    this.builtIn = false,
    DisplayOptions? options,
  }) : options = options ?? DisplayOptions();

  final String uid;

  /// The name given; empty on a built-in mode, which goes by its [when].
  String name;

  /// When it turns on by itself. A built-in mode's never changes.
  ModeWhen when;

  /// Portrait, Landscape or Big screen: always there, can't be renamed or
  /// deleted.
  final bool builtIn;

  final DisplayOptions options;

  String title(AppLocalizations l10n) => builtIn ? when.title(l10n) : name;

  Map<String, Object?> toJson() => {
    'uid': uid,
    'name': name,
    'when': when.name,
    'builtIn': builtIn,
    'options': displayToJson(options),
  };

  static DisplayMode? fromJson(Map<String, Object?> j) {
    final uid = j['uid'];
    final when = ModeWhen.values.asNameMap()[j['when']];
    if (uid is! String || when == null) return null;
    return DisplayMode(
      uid: uid,
      when: when,
      name: j['name'] as String? ?? '',
      builtIn: j['builtIn'] as bool? ?? false,
      options: displayFromJson(((j['options'] as Map?) ?? const {}).cast()),
    );
  }
}

/// Copies the options a display mode holds from [from] into [to].
void copyModeParts(DisplayOptions from, DisplayOptions to) => to
  ..twoUp = from.twoUp
  ..continuous = from.continuous
  ..reflow = from.reflow
  ..reflowFrom = from.reflowFrom
  ..fit = from.fit
  ..turnBy = from.turnBy
  ..advance = from.advance
  ..scrollStep = from.scrollStep
  ..reflowZoom = from.reflowZoom;

/// The options a display mode holds are the same in [a] and [b].
bool sameModeParts(DisplayOptions a, DisplayOptions b) =>
    a.twoUp == b.twoUp &&
    a.continuous == b.continuous &&
    a.reflow == b.reflow &&
    a.reflowFrom == b.reflowFrom &&
    a.fit == b.fit &&
    a.turnBy == b.turnBy &&
    a.advance == b.advance &&
    a.scrollStep == b.scrollStep &&
    a.reflowZoom == b.reflowZoom;

/// The display modes, in the order that settles which one turns on: the
/// first whose When matches, unless one is [pinned]. Every score is read
/// the same way; there are no options per score.
abstract final class DisplayModes {
  static final List<DisplayMode> all = defaults();

  /// The modes to list on this device: all but a built-in one it can't
  /// have. That one stays in [all], as settings can move between devices.
  static List<DisplayMode> get shown => [
    for (final m in all)
      if (_shows(m)) m,
  ];

  static bool _shows(DisplayMode m) => !m.builtIn || m.when.available;

  /// Moves a mode from place [from] to [to] in [shown]; one not shown keeps
  /// its place in [all].
  static void move(int from, int to) {
    final order = shown;
    order.insert(to, order.removeAt(from));
    final next = order.iterator;
    for (var i = 0; i < all.length; i++) {
      if (_shows(all[i]) && next.moveNext()) all[i] = next.current;
    }
  }

  /// The mode picked by hand on the Display card (its uid), which beats
  /// every When until it's unpinned; null: automatic.
  static String? pinned;

  /// The options the reader uses: [DisplayOptions.paper] and
  /// auto-advance's timing, for every mode, with the mode in use's own
  /// options copied in ([resolve]).
  static DisplayOptions live = DisplayOptions();

  /// Counts changes made outside an open reader (Settings, another
  /// window): readers and cards listen, to show them.
  static final changed = ValueNotifier(0);

  /// Where a score window hands a change to the main app to save
  /// (`ScoreWindowLink`); null in the main app.
  static void Function()? relay;

  /// The mode [live] was last filled from, and its options as filled, to
  /// tell an edit made on [live] from one made to the mode.
  static DisplayMode? _applied;
  static final _filled = DisplayOptions();

  /// Built-in modes' uids.
  static const portraitUid = 'portrait';
  static const landscapeUid = 'landscape';
  static const bigScreenUid = 'bigScreen';

  /// Big screen, Landscape, Portrait: Big screen first, as a big window is
  /// landscape too.
  static List<DisplayMode> defaults() => [
    DisplayMode(
      uid: bigScreenUid,
      when: ModeWhen.bigScreen,
      builtIn: true,
      options: DisplayOptions()
        ..twoUp = true
        ..fit = FitMode.page,
    ),
    DisplayMode(
      uid: landscapeUid,
      when: ModeWhen.landscape,
      builtIn: true,
      options: DisplayOptions()
        ..twoUp = true
        ..fit = FitMode.page,
    ),
    DisplayMode(
      uid: portraitUid,
      when: ModeWhen.portrait,
      builtIn: true,
      options: DisplayOptions()..fit = FitMode.page,
    ),
  ];

  static DisplayMode? byUid(String? uid) =>
      all.where((m) => m.uid == uid).firstOrNull;

  /// The mode for [s]: the pinned one, or else [automatic].
  static DisplayMode pick(ModeSituation s) => byUid(pinned) ?? automatic(s);

  /// The first mode whose When matches [s], pinned or not. Portrait or
  /// Landscape always matches, so there's always one.
  static DisplayMode automatic(ModeSituation s) =>
      all.where((m) => m.when.matches(s)).firstOrNull ??
      byUid(s.landscape ? landscapeUid : portraitUid)!;

  /// The mode [live] holds now (the last [resolve]'s).
  static DisplayMode? get inUse => _applied;

  /// [live], holding the mode for the reader's situation: the window's size
  /// now, and [inSetlist]. An edit made on [live] since the last call goes
  /// to the mode it was made in first.
  static DisplayOptions resolve({bool inSetlist = false}) {
    settle();
    final mode = pick(ModeSituation.now(inSetlist: inSetlist));
    if (!identical(mode, _applied) || !sameModeParts(mode.options, live)) {
      copyModeParts(mode.options, live);
      copyModeParts(live, _filled);
    }
    _applied = mode;
    return live;
  }

  /// Hands an edit made on [live] (the Display card, the reflow bar) to
  /// the mode it was made in.
  static void settle() {
    final applied = _applied;
    if (applied == null || sameModeParts(live, _filled)) return;
    if (all.contains(applied)) copyModeParts(live, applied.options);
    copyModeParts(live, _filled);
  }

  /// Pins [mode] (null: back to automatic).
  static void pin(DisplayMode? mode) {
    settle();
    pinned = mode?.uid;
  }

  /// A new mode of the user's own, copied from [from], first in the list
  /// so its When wins over the built-in ones. Picked by hand only until
  /// it's given a When.
  static DisplayMode add(String name, DisplayMode from) {
    settle();
    final mode = DisplayMode(
      uid: 'mode-${DateTime.now().microsecondsSinceEpoch}',
      when: ModeWhen.manual,
      name: name,
      options: from.options.copy(),
    );
    all.insert(0, mode);
    return mode;
  }

  /// Deletes [mode], one of the user's own.
  static void remove(DisplayMode mode) {
    if (mode.builtIn) return;
    settle();
    all.remove(mode);
    if (pinned == mode.uid) pinned = null;
  }

  /// Puts every mode back as on first run, and unpins.
  static void reset() {
    all
      ..clear()
      ..addAll(defaults());
    pinned = null;
    live = DisplayOptions();
    _applied = null;
  }

  static Map<String, Object?> toJson() {
    settle();
    return {
      'modes': [for (final m in all) m.toJson()],
      'pinned': pinned,
    };
  }

  /// Reads the saved modes. A built-in mode missing from them comes back
  /// with its first-run options, at the end.
  static void fromJson(Map<String, Object?> j) {
    final saved = [
      for (final m in (j['modes'] as List?) ?? const [])
        if (m is Map) ?DisplayMode.fromJson(m.cast()),
    ];
    if (saved.isEmpty) return;
    all
      ..clear()
      ..addAll(saved);
    for (final d in defaults()) {
      if (byUid(d.uid) == null) all.add(d);
    }
    final pin = j['pinned'];
    // One this device doesn't list couldn't be seen or unpicked.
    pinned = pin is String && shown.any((m) => m.uid == pin) ? pin : null;
    _applied = null;
  }
}
