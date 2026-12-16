import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Ignoring the second of two quick presses (Settings › Page turners and
/// shortcuts), for a pedal that bounces and turns two pages. Per action,
/// so Previous page right after Next page still works. Keys and MIDI ask
/// it before they run an action; touches and face gestures don't.
class DoublePress extends ChangeNotifier {
  static final shared = DoublePress();

  /// What the setting offers, in milliseconds; 0 is off.
  static const choices = [0, 200, 300, 500];

  /// What's suggested when a pedal bounces.
  static const suggested = 200;

  int _milliseconds = 0;

  /// How long the same action is ignored after it ran; 0 for never.
  int get milliseconds => _milliseconds;
  set milliseconds(int value) {
    _ran.clear();
    final ms = choices.contains(value) ? value : 0;
    if (ms == _milliseconds) return;
    _milliseconds = ms;
    notifyListeners();
  }

  /// The next of [choices], then off again.
  void cycle() => milliseconds =
      choices[(choices.indexOf(_milliseconds) + 1) % choices.length];

  /// When each action last ran.
  final _ran = <Object, Duration>{};

  static final _sinceStart = Stopwatch()..start();

  /// The time now, for presses that don't carry their own.
  @visibleForTesting
  Duration Function() clock = () => _sinceStart.elapsed;

  Duration get now => clock();

  /// When [event] happened: the system's time for it, so a page that's
  /// slow to draw doesn't make two presses look further apart.
  Duration timeOf(KeyEvent event) =>
      event.timeStamp > Duration.zero ? event.timeStamp : now;

  /// Asks to run [action] for a press [at] (now when null). Null: go
  /// ahead. Otherwise ignore the press: how long since the one that ran.
  /// Ignored presses don't start the time again.
  Duration? tooSoon(Object action, [Duration? at]) {
    if (_milliseconds == 0) return null;
    final time = at ?? now;
    if (_ran[action] case final last?) {
      final gap = time - last;
      if (!gap.isNegative && gap.inMilliseconds < _milliseconds) return gap;
    }
    _ran[action] = time;
    return null;
  }
}
