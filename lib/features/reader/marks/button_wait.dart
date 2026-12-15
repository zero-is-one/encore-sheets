import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../midi/midi_hub.dart';
import '../practice/practice_tools.dart';
import 'score_marks.dart';

/// A wait to count down: [count] seconds or beats, each [step] long.
typedef WaitLength = ({int count, Duration step});

/// [b]'s wait. Bars are counted at the button's own tempo if it sets one,
/// else the metronome's, and in the metronome's beats per bar.
WaitLength waitLength(PageButton b, Metronome metronome) {
  if (b.waitUnit == WaitUnit.seconds) {
    return (count: b.wait, step: const Duration(seconds: 1));
  }
  final own = b.action == ButtonAction.tempo
      ? int.tryParse(b.value.trim())
      : null;
  final bpm = (own ?? metronome.bpm).clamp(Metronome.minBpm, Metronome.maxBpm);
  return (
    count: b.wait * metronome.beatsPerBar,
    step: Duration(microseconds: 60000000 ~/ bpm),
  );
}

/// Acting now, [b] would stop what's running (or, resuming a track that's
/// already playing, start nothing).
bool buttonStops(
  PageButton b,
  PracticeTools tools, {
  required bool scrolling,
}) => switch (b.action) {
  ButtonAction.metronome => tools.metronome.running,
  ButtonAction.audio => tools.trackPlaying,
  ButtonAction.audioResume => tools.track.playing,
  ButtonAction.autoscroll => scrolling,
  _ => false,
};

/// [b] has nothing to start (no track, no MIDI device), so it says so at
/// once rather than after its wait.
bool buttonHasNothing(PageButton b, PracticeTools tools) => switch (b.action) {
  ButtonAction.audio ||
  ButtonAction.audioResume ||
  ButtonAction.audioFrom => !tools.track.linked,
  ButtonAction.midi => b.midi.isEmpty || MidiHub.shared.connected.isEmpty,
  _ => false,
};

/// What tapping a button comes to ([ButtonCountdown.tap]).
enum WaitTap { act, wait, cancel }

/// The one on-page button waiting to act, and how far its countdown is.
/// Notifies as it starts, on each second or beat, and as it ends.
class ButtonCountdown extends ChangeNotifier {
  PageButton? _button;
  Timer? _end;
  Timer? _ticks;

  /// The button waiting, or null.
  PageButton? get button => _button;

  /// Seconds or beats in the whole wait, and how many have gone.
  int total = 0;
  int done = 0;
  int get left => total - done;

  /// How long each of them lasts.
  Duration step = Duration.zero;

  /// [b] was tapped, or run by a pedal. It acts now when it has no wait or
  /// with [atOnce] (it stops something); tapped while it waits, it's called
  /// off; otherwise it starts waiting, in place of any other, and [onDone]
  /// runs when the time is up.
  WaitTap tap(
    PageButton b, {
    required bool atOnce,
    required WaitLength length,
    required VoidCallback onDone,
  }) {
    final waiting = _button;
    if (atOnce || !b.waits) {
      if (waiting != null && waiting.action.worksWith(b.action)) cancel();
      return WaitTap.act;
    }
    if (identical(waiting, b)) {
      cancel();
      return WaitTap.cancel;
    }
    _stop();
    _button = b;
    total = length.count;
    step = length.step;
    // Its own timer, so the wait is its exact length however the ticks run.
    _end = Timer(step * total, () {
      cancel();
      onDone();
    });
    _ticks = Timer.periodic(step, (_) {
      if (left <= 1) return;
      done++;
      notifyListeners();
    });
    notifyListeners();
    return WaitTap.wait;
  }

  /// Calls off the wait, if there is one.
  void cancel() {
    if (_button == null) return;
    _stop();
    notifyListeners();
  }

  void _stop() {
    _end?.cancel();
    _ticks?.cancel();
    _button = null;
    total = done = 0;
  }

  @override
  void dispose() {
    _stop();
    super.dispose();
  }
}
