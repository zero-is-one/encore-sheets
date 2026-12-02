import 'dart:async';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import 'audio/sound.dart';
import 'audio/wav.dart';

/// Metronome state: tempo, time signature, Start / Stop, how it keeps time
/// ([sound] clicks and / or [flash] of the page border), tap tempo, count
/// in (stop after N bars) and autoturn (turn the page every N beats, via
/// [onAutoTurn]). The click is one generated bar looped by the audio
/// player, so it keeps steady time; the beat counter follows a timer.
class Metronome extends ChangeNotifier {
  static const minBpm = 30;
  static const maxBpm = 240;

  int bpm = 108;
  int beatsPerBar = 3;
  bool running = false;

  /// Keep time with a click.
  bool sound = true;

  /// Keep time with a pulsing border around the score.
  bool flash = false;

  /// 0-based beat within the bar while running.
  int beat = 0;

  /// Beats since it started (for count in and autoturn).
  int beatsCounted = 0;

  bool countIn = false;
  int countInBars = 2;

  bool autoturn = false;

  /// Beats on each page before autoturn turns it.
  int beatsPerPage = 48;

  /// Turns the page (set by the reader).
  VoidCallback? onAutoTurn;

  /// Called when a setting changes (tempo, metre, how it keeps time, count
  /// in, autoturn), not on each beat, so the reader can save them with the
  /// score.
  VoidCallback? onSettingsChanged;

  void _changed() {
    notifyListeners();
    onSettingsChanged?.call();
  }

  /// Settings saved with a score, as JSON.
  Map<String, Object?> toJson() => {
    'bpm': bpm,
    'meter': beatsPerBar,
    'sound': sound,
    'flash': flash,
    'countIn': countIn,
    'countInBars': countInBars,
    'autoturn': autoturn,
    'beatsPerPage': beatsPerPage,
  };

  /// Restores settings saved by [toJson]; missing ones keep their default.
  void restore(Map<String, Object?> j) {
    bpm = ((j['bpm'] as int?) ?? bpm).clamp(minBpm, maxBpm);
    beatsPerBar = ((j['meter'] as int?) ?? beatsPerBar).clamp(1, 16);
    sound = j['sound'] as bool? ?? sound;
    flash = j['flash'] as bool? ?? flash;
    countIn = j['countIn'] as bool? ?? countIn;
    countInBars = ((j['countInBars'] as int?) ?? countInBars).clamp(1, 16);
    autoturn = j['autoturn'] as bool? ?? autoturn;
    beatsPerPage = ((j['beatsPerPage'] as int?) ?? beatsPerPage).clamp(1, 999);
    notifyListeners();
  }

  Timer? _tick;
  final List<DateTime> _taps = [];
  final _sound = Sound();

  /// Counts starts and restarts, so a slow one that's been overtaken (or
  /// stopped) gives up.
  int _run = 0;

  Object get _barKey => ('metronome', bpm, beatsPerBar);
  Uint8List _bar() => metronomeBar(bpm, beatsPerBar);

  /// Loads the click for the current tempo and metre, so Start sounds at
  /// once (the first load creates the player and writes the file).
  Future<void> prepare() async {
    if (sound && !running) await _sound.load(_barKey, _bar, loop: true);
  }

  /// (Re)starts the beats and the click together from beat one, once the
  /// click is loaded, or stops both. Starting the beats first would run
  /// them ahead of a click that is still loading.
  void _click() {
    final run = ++_run;
    _tick?.cancel();
    beat = 0;
    if (!running) {
      unawaited(_sound.stop());
      return;
    }
    unawaited(_begin(run));
  }

  Future<void> _begin(int run) async {
    if (sound) {
      await _sound.load(_barKey, _bar, loop: true);
      if (run != _run) return;
      unawaited(_sound.playMade(_barKey, _bar, loop: true));
    } else {
      unawaited(_sound.stop());
    }
    _startTicking();
  }

  /// Tempo marking for [bpm]. Italian musical terms, the same in every
  /// language, so not localized.
  String get tempoName => switch (bpm) {
    < 60 => 'Largo',
    < 76 => 'Adagio',
    < 108 => 'Andante',
    < 120 => 'Moderato',
    < 168 => 'Allegro',
    _ => 'Presto',
  };

  void setBpm(int value) {
    bpm = value.clamp(minBpm, maxBpm);
    if (running) _click();
    _changed();
  }

  void setBeatsPerBar(int value) {
    beatsPerBar = value;
    beat = 0;
    if (running) _click();
    _changed();
  }

  /// Starts from the first beat, or stops.
  void toggle() {
    running = !running;
    beatsCounted = 0;
    _click();
    notifyListeners();
  }

  void setSound(bool on) {
    sound = on;
    _click();
    _changed();
  }

  void setFlash(bool on) {
    flash = on;
    _changed();
  }

  /// Tap tempo: the average gap between the last few taps (within 2 s of
  /// each other) sets [bpm].
  void tap([DateTime? now]) {
    final t = now ?? DateTime.now();
    if (_taps.isNotEmpty &&
        t.difference(_taps.last) > const Duration(seconds: 2)) {
      _taps.clear();
    }
    _taps.add(t);
    if (_taps.length > 5) _taps.removeAt(0);
    if (_taps.length < 2) return;
    final gap =
        _taps.last.difference(_taps.first).inMicroseconds / (_taps.length - 1);
    setBpm((60e6 / gap).round());
  }

  void setCountIn({bool? on, int? bars}) {
    countIn = on ?? countIn;
    countInBars = (bars ?? countInBars).clamp(1, 16);
    _changed();
  }

  void setAutoturn({bool? on, int? beats}) {
    autoturn = on ?? autoturn;
    beatsPerPage = (beats ?? beatsPerPage).clamp(1, 999);
    _changed();
  }

  void _startTicking() {
    _tick?.cancel();
    _tick = Timer.periodic(
      Duration(microseconds: 60e6 ~/ bpm),
      (_) => _onBeat(),
    );
  }

  void _onBeat() {
    beat = (beat + 1) % beatsPerBar;
    beatsCounted++;
    if (autoturn && beatsCounted % beatsPerPage == 0) onAutoTurn?.call();
    if (countIn && beatsCounted >= countInBars * beatsPerBar) return toggle();
    notifyListeners();
  }

  @override
  void dispose() {
    _tick?.cancel();
    unawaited(_sound.dispose());
    super.dispose();
  }
}
