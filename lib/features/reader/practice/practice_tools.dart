import 'dart:async';

import 'package:material_ui/material_ui.dart';

/// A finished recording.
typedef Take = ({String name, Duration length});

/// State of the reader's practice tools (metronome, tuner, recorder,
/// piano). Owned by the reader, so a running metronome or recording keeps
/// going while the popover is closed. No sound or microphone yet: the
/// metronome only counts beats, the recorder only times takes and the
/// tuner shows a fixed reading.
class PracticeTools extends ChangeNotifier {
  // Metronome.
  int bpm = 108;
  int beatsPerBar = 3;
  bool ticking = false;

  /// 0-based beat within the bar while [ticking].
  int beat = 0;
  Timer? _tick;

  // Tuner.
  int referencePitch = 440;
  final String heardNote = 'A';
  final int heardCents = 4;

  // Recorder.
  Duration? recording;
  Timer? _clock;
  final List<Take> takes = [
    (name: 'Take 3', length: const Duration(minutes: 2, seconds: 10)),
    (name: 'Take 2', length: const Duration(seconds: 58)),
    (name: 'Take 1', length: const Duration(minutes: 1, seconds: 42)),
  ];

  // Piano.
  String? lastNote;

  static const minBpm = 30;
  static const maxBpm = 240;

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
    if (ticking) _startTicking();
    notifyListeners();
  }

  void setBeatsPerBar(int value) {
    beatsPerBar = value;
    beat = 0;
    notifyListeners();
  }

  void toggleMetronome() {
    ticking = !ticking;
    beat = 0;
    if (ticking) {
      _startTicking();
    } else {
      _tick?.cancel();
    }
    notifyListeners();
  }

  void _startTicking() {
    _tick?.cancel();
    _tick = Timer.periodic(Duration(milliseconds: 60000 ~/ bpm), (_) {
      beat = (beat + 1) % beatsPerBar;
      notifyListeners();
    });
  }

  void setReferencePitch(int value) {
    referencePitch = value.clamp(415, 466);
    notifyListeners();
  }

  void toggleRecording() {
    if (recording case final length?) {
      _clock?.cancel();
      takes.insert(0, (name: 'Take ${takes.length + 1}', length: length));
      recording = null;
    } else {
      recording = Duration.zero;
      _clock = Timer.periodic(const Duration(seconds: 1), (_) {
        recording = recording! + const Duration(seconds: 1);
        notifyListeners();
      });
    }
    notifyListeners();
  }

  void playNote(String note) {
    lastNote = note;
    notifyListeners();
  }

  @override
  void dispose() {
    _tick?.cancel();
    _clock?.cancel();
    super.dispose();
  }
}

/// "1:42" for a take or the running recording.
String formatDuration(Duration d) =>
    '${d.inMinutes}:${(d.inSeconds % 60).toString().padLeft(2, '0')}';
