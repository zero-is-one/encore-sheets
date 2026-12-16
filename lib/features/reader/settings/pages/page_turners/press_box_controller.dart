import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../../midi/midi_hub.dart';
import '../../app_prefs.dart';
import '../../double_press.dart';
import 'pedal_press.dart';

/// Where the setup of a left and a right pedal is.
enum PedalStep {
  left(ReaderAction.previous),
  right(ReaderAction.next),
  done(null);

  const PedalStep(this.action);

  /// What the pedal pressed in this step will do.
  final ReaderAction? action;
}

/// What keeps the setup waiting for another press.
enum PedalProblem {
  /// Nothing heard for a while.
  quiet,

  /// The second press was the same as the first.
  same,

  /// The press runs something other than turning pages
  /// ([PedalSetup.asking]).
  inUse,

  /// The MIDI press opens a score ([PedalSetup.asking]), which comes
  /// before any action.
  opensScore,

  /// A MIDI press, while Restrictions lock connections.
  locked,
}

/// Setting up a left and a right pedal. Nothing is saved until both are
/// heard.
class PedalSetup {
  PedalStep step = PedalStep.left;
  PedalProblem? problem;

  /// The press [PedalProblem.inUse] or [PedalProblem.opensScore] is
  /// about.
  PedalPress? asking;

  /// The pedals heard. [left] stays null for a player with one pedal.
  PedalPress? left;
  PedalPress? right;

  /// Puts every key and MIDI message back; null when nothing changed.
  VoidCallback? undo;

  /// The page shown for trying the pedals.
  int tryPage = 4;

  /// When [right] was heard: its bounces aren't a try.
  Duration? _doneAt;
}

/// The same press twice in quick succession, [gap] apart: the second was
/// [ignored], or the pedal may bounce.
typedef QuickPress = ({PedalPress press, Duration gap, bool ignored});

/// The box at the top of the Page turners page: the last press heard, and
/// the setup of a left and a right pedal.
class PressBoxController extends ChangeNotifier {
  /// With nothing heard for this long, the setup shows what to check.
  static const quietAfter = Duration(seconds: 10);

  /// Two of the same press this close are a bounce, not two presses.
  static const _bounce = Duration(milliseconds: 150);

  /// In the setup, where a second press would count as the other pedal,
  /// anything this close is still the first.
  static const _settle = Duration(milliseconds: 300);

  /// The last press heard; null before the first and during the setup.
  PedalPress? hit;

  /// The action list for [hit] is open.
  bool picking = false;

  QuickPress? quick;

  /// Null when no setup is running.
  PedalSetup? setup;

  ({PedalPress press, Duration at})? _last;
  Timer? _quiet;

  @override
  void dispose() {
    _quiet?.cancel();
    super.dispose();
  }

  /// [press] was heard [at] (now when null).
  void heard(PedalPress press, [Duration? at]) {
    final time = at ?? DoublePress.shared.now;
    final last = _last;
    final gap = last?.press == press ? time - last!.at : null;
    _last = (press: press, at: time);
    final s = setup;
    if (s != null && s.step != PedalStep.done) {
      if (gap == null || gap >= _settle) _setupHeard(s, press, time);
      return notifyListeners();
    }
    if (s?._doneAt case final done?
        when press == s!.right && time - done < _settle) {
      return;
    }
    _show(press, gap, time);
    notifyListeners();
  }

  void _show(PedalPress press, Duration? gap, Duration time) {
    final opensScore = press is MidiPress && press.opensScore != null;
    final action = opensScore ? null : press.action;
    final tooSoon = action == null
        ? null
        : DoublePress.shared.tooSoon(action, time);
    final bounced =
        gap != null &&
        gap < _bounce &&
        !opensScore &&
        DoublePress.shared.milliseconds == 0;
    quick = tooSoon != null
        ? (press: press, gap: tooSoon, ignored: true)
        : bounced
        ? (press: press, gap: gap, ignored: false)
        : null;
    if (hit != press) picking = false;
    hit = press;
    if (tooSoon != null) return;
    if (setup case final s?) {
      if (action == ReaderAction.next) s.tryPage++;
      if (action == ReaderAction.previous && s.tryPage > 1) s.tryPage--;
    }
  }

  void togglePicking() {
    picking = !picking;
    notifyListeners();
  }

  /// Sets [hit] to run [action].
  void pick(ReaderAction action) {
    hit?.bind(action);
    picking = false;
    notifyListeners();
  }

  void removeHit() {
    hit?.unbind();
    picking = false;
    notifyListeners();
  }

  /// Turns on ignoring double presses, for a pedal that bounces.
  void ignoreDoubles() {
    DoublePress.shared.milliseconds = DoublePress.suggested;
    quick = null;
    notifyListeners();
  }

  /// Starts the setup, or starts it again.
  void startSetup() {
    setup = PedalSetup();
    _clear();
    _waitQuietly();
    notifyListeners();
  }

  /// Ends the setup: before it's done, with nothing changed.
  void endSetup() {
    _quiet?.cancel();
    setup = null;
    _clear();
    notifyListeners();
  }

  /// Ends the setup and puts everything back as it was before.
  void undoSetup() {
    setup?.undo?.call();
    endSetup();
  }

  /// Takes the key asked about from its action ([PedalProblem.inUse]).
  void useAnyway() {
    final s = setup;
    final press = s?.asking;
    if (s == null || press == null || s.problem != PedalProblem.inUse) return;
    _accept(s, press, DoublePress.shared.now);
    notifyListeners();
  }

  /// With one pedal: it turns forward, and nothing turns back.
  void useForNextOnly() {
    final s = setup;
    if (s == null || s.left == null) return;
    final only = s.left!;
    s.left = null;
    _finish(s, only, DoublePress.shared.now);
    notifyListeners();
  }

  void _clear() {
    hit = null;
    picking = false;
    quick = null;
    _last = null;
  }

  void _waitQuietly() {
    _quiet?.cancel();
    _quiet = Timer(quietAfter, () {
      final s = setup;
      if (s == null || s.problem != null) return;
      s.problem = PedalProblem.quiet;
      notifyListeners();
    });
  }

  void _setupHeard(PedalSetup s, PedalPress press, Duration time) {
    s
      ..problem = null
      ..asking = null;
    _quiet?.cancel();
    if (press.locked) {
      s.problem = PedalProblem.locked;
    } else if (s.step == PedalStep.right && press == s.left) {
      s.problem = PedalProblem.same;
    } else if (press is MidiPress && press.opensScore != null) {
      s
        ..problem = PedalProblem.opensScore
        ..asking = press;
    } else if (_busy(press.action)) {
      s
        ..problem = PedalProblem.inUse
        ..asking = press;
    } else {
      _accept(s, press, time);
    }
  }

  /// Whether a press running [a] does something other than turn pages.
  static bool _busy(ReaderAction? a) =>
      a != null && a != ReaderAction.next && a != ReaderAction.previous;

  void _accept(PedalSetup s, PedalPress press, Duration time) {
    s
      ..problem = null
      ..asking = null;
    if (s.step == PedalStep.right) return _finish(s, press, time);
    s
      ..left = press
      ..step = PedalStep.right;
    _waitQuietly();
  }

  void _finish(PedalSetup s, PedalPress right, Duration time) {
    _quiet?.cancel();
    final undo = _snapshot();
    for (final (press, action) in [
      (s.left, ReaderAction.previous),
      (right, ReaderAction.next),
    ]) {
      if (press == null || press.action == action) continue;
      press.bind(action);
      s.undo = undo;
    }
    s
      ..right = right
      ..problem = null
      ..step = PedalStep.done
      .._doneAt = time;
    hit = null;
    quick = null;
  }

  /// Puts the keys and MIDI messages back as they are now.
  static VoidCallback _snapshot() {
    final keys = {
      for (final e in InputBindings.shared.keys.entries) e.key: [...e.value],
    };
    final midi = {
      for (final e in MidiHub.shared.bindings.entries) e.key: [...e.value],
    };
    return () {
      InputBindings.shared.restore(keys);
      MidiHub.shared.restoreBindings(midi);
    };
  }
}
