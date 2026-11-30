import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'audio_track.dart';
import 'metronome.dart';

export 'audio_track.dart';
export 'metronome.dart';

/// A finished recording.
typedef Take = ({String name, Duration length});

/// State of the reader's practice tools ([metronome], tuner, recorder,
/// piano, linked [track]), passing on the metronome's and track's changes.
/// Owned by the reader, so a running metronome, recording or track keeps
/// going while the popover is closed. No sound or microphone yet: the
/// recorder only times takes, the tuner shows a fixed reading, its
/// reference tone is silent and the track only moves its play head.
class PracticeTools extends ChangeNotifier {
  PracticeTools() {
    metronome.addListener(notifyListeners);
    track.addListener(notifyListeners);
  }

  final metronome = Metronome();

  /// The score's linked recording.
  final track = AudioTrack();

  bool get trackPlaying => track.playing;

  /// Plays or pauses the track (Space in its panel, the "Play/pause audio"
  /// pedal binding).
  void toggleTrack() => track.toggle();

  /// Records a page turn as a cue while recording cues (see
  /// [AudioTrack.addCue]); [page] is 1-based.
  void addCue(int page) => track.addCue(page);

  // Tuner.
  int referencePitch = 440;
  final String heardNote = 'A';
  final int heardCents = 4;

  /// Tuner mode: listen to the instrument, or produce a reference tone.
  bool toneMode = false;

  /// Note (index into [noteNames]) and octave of the reference tone.
  int toneNote = 9;
  int toneOctave = 4;
  bool tonePlaying = false;

  static const noteNames = [
    'C', 'C♯', 'D', 'E♭', 'E', 'F', 'F♯', 'G', 'A♭', 'A', 'B♭', 'B', //
  ];

  /// "A4" for the reference tone.
  String get toneName => '${noteNames[toneNote]}$toneOctave';

  /// Frequency of the reference tone in Hz, from [referencePitch] (A4).
  double get toneHz {
    final semitones = (toneOctave - 4) * 12 + toneNote - 9;
    return referencePitch * math.pow(2, semitones / 12).toDouble();
  }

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

  void setReferencePitch(int value) {
    referencePitch = value.clamp(415, 466);
    notifyListeners();
  }

  void setToneMode(bool tone) {
    toneMode = tone;
    if (!tone) tonePlaying = false;
    notifyListeners();
  }

  void setToneNote(int note) {
    toneNote = note;
    notifyListeners();
  }

  void setToneOctave(int octave) {
    toneOctave = octave.clamp(2, 6);
    notifyListeners();
  }

  void toggleTone() {
    tonePlaying = !tonePlaying;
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
    metronome.dispose();
    track.dispose();
    _clock?.cancel();
    super.dispose();
  }
}

/// "1:42" for a take or the running recording.
String formatDuration(Duration d) =>
    '${d.inMinutes}:${(d.inSeconds % 60).toString().padLeft(2, '0')}';
