import 'dart:async';

import 'package:material_ui/material_ui.dart';

/// How the metronome keeps time: not at all, a tick, a pulsing border
/// around the score, or both.
enum MetronomeMode {
  off('Off'),
  audible('Audible'),
  visible('Visible'),
  both('Both');

  const MetronomeMode(this.label);
  final String label;

  bool get showsPulse => this == visible || this == both;
}

/// Metronome state: tempo, time signature and mode, plus tap tempo,
/// count-in (stop after N measures) and autoturn (turn the page every N
/// beats, via [onAutoTurn]). No sound yet: Audible only counts beats.
class Metronome extends ChangeNotifier {
  static const minBpm = 30;
  static const maxBpm = 240;

  int bpm = 108;
  int beatsPerBar = 3;
  MetronomeMode mode = MetronomeMode.off;

  /// 0-based beat within the bar while running.
  int beat = 0;

  /// Beats since it started (for count-in and autoturn).
  int beatsCounted = 0;

  bool countIn = false;
  int countInMeasures = 2;

  bool autoturn = false;

  /// Beats on each page before autoturn turns it (0: not set).
  int beatsPerPage = 0;

  /// Turns the page (set by the reader).
  VoidCallback? onAutoTurn;

  Timer? _tick;
  final List<DateTime> _taps = [];

  bool get running => mode != MetronomeMode.off;

  /// Tempo marking for [bpm].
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
    if (running) _startTicking();
    notifyListeners();
  }

  void setBeatsPerBar(int value) {
    beatsPerBar = value;
    beat = 0;
    notifyListeners();
  }

  /// Starts (or stops, with [MetronomeMode.off]) from the first beat.
  void setMode(MetronomeMode value) {
    final wasRunning = running;
    mode = value;
    if (!running) {
      _tick?.cancel();
    } else if (!wasRunning) {
      beat = 0;
      beatsCounted = 0;
      _startTicking();
    }
    notifyListeners();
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

  void setCountIn({bool? on, int? measures}) {
    countIn = on ?? countIn;
    countInMeasures = (measures ?? countInMeasures).clamp(1, 16);
    notifyListeners();
  }

  void setAutoturn({bool? on, int? beats}) {
    autoturn = on ?? autoturn;
    beatsPerPage = (beats ?? beatsPerPage).clamp(0, 999);
    notifyListeners();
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
    if (autoturn && beatsPerPage > 0 && beatsCounted % beatsPerPage == 0) {
      onAutoTurn?.call();
    }
    if (countIn && beatsCounted >= countInMeasures * beatsPerBar) {
      return setMode(MetronomeMode.off);
    }
    notifyListeners();
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }
}
