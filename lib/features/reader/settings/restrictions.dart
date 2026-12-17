import 'dart:async';

import 'package:flutter/widgets.dart';

import '../../../core/app_work.dart';
import '../../../core/l10n/l10n.dart';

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

/// A tool a [Restriction] locks, and the passcode opens by itself.
enum LockedTool {
  annotate(Restriction.annotations),
  crop(Restriction.annotations),
  rearrange(Restriction.annotations),
  actionButtons(Restriction.annotations),
  share(Restriction.importShare),
  import(Restriction.importShare),
  present(Restriction.connections),
  ensemble(Restriction.connections),
  sync(Restriction.connections),
  ai(Restriction.connections),
  midi(Restriction.connections);

  const LockedTool(this.restriction);
  final Restriction restriction;

  String label(AppLocalizations l10n) => switch (this) {
    annotate => l10n.toolsAnnotate,
    crop => l10n.toolsCrop,
    rearrange => l10n.toolsRearrange,
    actionButtons => l10n.toolsActionButtons,
    share => l10n.commonShare,
    import => l10n.browseImport,
    present => l10n.toolsPresent,
    ensemble => l10n.toolsEnsemble,
    sync => l10n.toolsSync,
    ai => l10n.settingsAiConnections,
    midi => l10n.settingsMidiSetup,
  };
}

/// Passcode locks for a shared school or orchestra tablet.
///
/// The passcode opens one locked tool ([open]). Whoever shows the tool
/// closes it here too ([close]); all of them close when the app goes to the
/// background. What a tool left running (an Ensemble session, Present) goes
/// on, but changing or ending it takes the tool, and so the passcode, again.
class Restrictions extends ChangeNotifier {
  static final shared = Restrictions();

  String? passcode;
  final Set<Restriction> locked = {};

  bool get any => passcode != null && locked.isNotEmpty;

  /// Whether [r] is locked, for what happens by itself. A tool asks
  /// [locksTool].
  bool locks(Restriction r) => passcode != null && locked.contains(r);

  void update(VoidCallback change) {
    change();
    notifyListeners();
  }

  // Tools opened with the passcode.

  final Set<LockedTool> _opened = {};
  Set<LockedTool> get opened => {..._opened};

  /// Whether [t] is locked, and not open with the passcode.
  bool locksTool(LockedTool t) => locks(t.restriction) && !_opened.contains(t);

  AppLifecycleListener? _lifecycle;
  Timer? _leaving;

  /// The passcode was given for [t]: only it opens, until [close].
  void open(LockedTool t) {
    if (!locks(t.restriction) || !_opened.add(t)) return;
    if (_lifecycle == null) {
      _lifecycle = AppLifecycleListener(onHide: _hidden);
      AppWork.changes.addListener(_workChanged);
    }
    notifyListeners();
  }

  void close(LockedTool t) {
    if (!_opened.remove(t)) return;
    if (_opened.isEmpty) _stopWatching();
    notifyListeners();
  }

  void closeAll() {
    if (_opened.isEmpty) return;
    _opened.clear();
    _stopWatching();
    notifyListeners();
  }

  void _stopWatching() {
    _lifecycle?.dispose();
    _lifecycle = null;
    _leaving?.cancel();
    _leaving = null;
    AppWork.changes.removeListener(_workChanged);
  }

  /// The app went to the background: everything locks again, unless the
  /// tool itself sent the user to another app's screen or has a job to
  /// finish.
  void _hidden() {
    if (!AppWork.busy) closeAll();
  }

  /// A picker's answer comes a moment before the app is back in front; a
  /// job may end with nobody there. Still out of sight after a moment: it
  /// locks.
  void _workChanged() {
    _leaving?.cancel();
    _leaving = null;
    if (AppWork.busy || !_outOfSight) return;
    _leaving = Timer(const Duration(seconds: 2), () {
      if (_outOfSight && !AppWork.busy) closeAll();
    });
  }

  static bool get _outOfSight =>
      switch (WidgetsBinding.instance.lifecycleState) {
        AppLifecycleState.hidden ||
        AppLifecycleState.paused ||
        AppLifecycleState.detached => true,
        _ => false,
      };

  // Wrong tries, at every keypad together, and kept over a restart.

  /// Wrong tries in a row before the first wait.
  static const freeTries = 5;

  /// The wait after the last free try, and after each wrong one that
  /// follows.
  static const waits = [
    Duration(seconds: 30),
    Duration(minutes: 1),
    Duration(minutes: 2),
    Duration(minutes: 5),
  ];

  /// Replaced in tests.
  DateTime Function() now = DateTime.now;

  int wrongTries = 0;
  DateTime? waitUntil;

  Duration get _wait =>
      waits[(wrongTries - freeTries).clamp(0, waits.length - 1)];

  /// How long until the passcode can be tried again (zero: now).
  Duration get waitLeft {
    final until = waitUntil;
    if (until == null) return Duration.zero;
    final left = until.difference(now());
    // The device's clock was set back: no longer than a whole wait.
    if (left > _wait) {
      waitUntil = now().add(_wait);
      return _wait;
    }
    return left.isNegative ? Duration.zero : left;
  }

  /// Tries [code]. A right one forgets the wrong tries; during a wait none
  /// is right.
  bool tryCode(String code) {
    if (waitLeft > Duration.zero) return false;
    final right = code == passcode;
    update(() {
      wrongTries = right ? 0 : wrongTries + 1;
      waitUntil = wrongTries < freeTries ? null : now().add(_wait);
    });
    return right;
  }
}
