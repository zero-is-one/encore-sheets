import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../core/audio/live_tone.dart';
import '../../../core/storage/app_storage.dart';
import 'audio/mic.dart';
import 'audio/pitch.dart';
import 'audio/sound.dart';
import 'audio/wav.dart';
import 'audio_track.dart';
import 'metronome.dart';
import 'practice_store.dart';
import 'practice_tool.dart';

export 'audio_track.dart';
export 'metronome.dart';
export 'practice_tool.dart';

/// A finished recording, and its file (none for the sample takes).
typedef Take = ({String name, Duration length, String? path});

/// The name for a new take: one past the highest "Take N" among [takes],
/// so deleting an earlier take never repeats a name.
String nextTakeName(List<Take> takes) {
  var highest = 0;
  for (final t in takes) {
    final n = RegExp(r'^Take (\d+)$').firstMatch(t.name)?.group(1);
    final i = n == null ? null : int.tryParse(n);
    if (i != null && i > highest) highest = i;
  }
  return 'Take ${highest + 1}';
}

/// State of the reader's practice tools ([metronome], tuner, recorder,
/// linked [track]), passing on the metronome's and track's changes.
/// Owned by the reader, so a running metronome, recording or track keeps
/// going while the popover is closed. With [scoreId] (a saved library),
/// takes, the linked track and the metronome and tuner settings are kept
/// with that score. The reference tone starts on the tonic of [key] (the
/// score's key signature, "B♭ major") until one is picked.
class PracticeTools extends ChangeNotifier {
  PracticeTools({this.scoreId, String key = ''})
    : track = AudioTrack(sample: scoreId == null || !AppStorage.persistent) {
    if (tonicOf(key) case final note?) toneNote = note;
    metronome.addListener(notifyListeners);
    track.addListener(notifyListeners);
    if (scoreId case final id? when AppStorage.persistent) {
      PracticeStore.load(id, this);
      _save = () => PracticeStore.save(id, this);
      track.onSaved = _save;
      metronome.onSettingsChanged = _save;
    } else {
      takes.addAll(const [
        (name: 'Take 3', length: Duration(minutes: 2, seconds: 10), path: null),
        (name: 'Take 2', length: Duration(seconds: 58), path: null),
        (name: 'Take 1', length: Duration(minutes: 1, seconds: 42), path: null),
      ]);
    }
  }

  final int? scoreId;
  final metronome = Metronome();

  /// The tool picked in the popover's rail.
  PracticeTool selected = PracticeTool.metronome;

  void select(PracticeTool tool) {
    if (tool == selected) return;
    selected = tool;
    notifyListeners();
  }

  /// [tool] is running: the metronome or the track playing, the tuner
  /// listening, the tone sounding, or a take recording or playing.
  bool isRunning(PracticeTool tool) => switch (tool) {
    PracticeTool.metronome => metronome.running,
    PracticeTool.tuner => listening,
    PracticeTool.tone => tonePlaying,
    PracticeTool.record => recording != null || playingTake != null,
    PracticeTool.track => track.playing,
  };

  /// Running tools, in the order they started.
  final _running = <PracticeTool>[];

  /// The tool the top bar shows and the popover opens on: the selected one
  /// if it's running, else the last one started, else the selected one.
  PracticeTool get shown =>
      isRunning(selected) ? selected : (_running.lastOrNull ?? selected);

  @override
  void notifyListeners() {
    _running.removeWhere((t) => !isRunning(t));
    for (final t in PracticeTool.values) {
      if (isRunning(t) && !_running.contains(t)) _running.add(t);
    }
    super.notifyListeners();
  }

  /// The score's linked recording.
  final AudioTrack track;

  bool get trackPlaying => track.playing;

  /// Plays or pauses the track (Space in its panel, the "Play/pause audio"
  /// pedal binding).
  void toggleTrack() => track.toggle();

  /// Records a page turn as a cue while recording cues (see
  /// [AudioTrack.addCue]); [page] is 1-based.
  void addCue(int page) => track.addCue(page);

  // Tuner.
  int referencePitch = 440;

  /// What the tuner last heard (a dash before anything is heard).
  String heardNote = '–';
  int heardCents = 0;
  double? heardHz;

  /// The microphone is on for the tuner; [micDenied] if it couldn't be.
  bool listening = false;
  bool micDenied = false;
  final _ear = PitchListener();

  /// Note (index into [noteNames]) and octave of the reference tone.
  int toneNote = 9;
  int toneOctave = 4;
  bool tonePlaying = false;
  final _tone = LiveTone();

  static const noteNames = [
    'C', 'C♯', 'D', 'E♭', 'E', 'F', 'F♯', 'G', 'A♭', 'A', 'B♭', 'B', //
  ];

  /// Index into [noteNames] of the tonic of [key] ("B♭ major", "F# minor",
  /// "Eb", "Cm"), or null when it doesn't start with a note name.
  static int? tonicOf(String key) {
    // A letter right after the note (other than m for minor/major) means a
    // word ("Dorian"), not a key.
    final m = RegExp(r'^\s*([A-Ga-g])([♯#♭b]?)(?![a-ln-zA-Z])').firstMatch(key);
    if (m == null) return null;
    const steps = {'C': 0, 'D': 2, 'E': 4, 'F': 5, 'G': 7, 'A': 9, 'B': 11};
    final shift = switch (m[2]) {
      '♯' || '#' => 1,
      '♭' || 'b' => -1,
      _ => 0,
    };
    return (steps[m[1]!.toUpperCase()]! + shift) % 12;
  }

  /// Tuner settings saved with a score, as JSON.
  Map<String, Object?> tunerJson() => {
    'reference': referencePitch,
    'note': toneNote,
    'octave': toneOctave,
  };

  /// Restores settings saved by [tunerJson].
  void restoreTuner(Map<String, Object?> j) {
    referencePitch = ((j['reference'] as int?) ?? referencePitch).clamp(
      415,
      466,
    );
    toneNote = ((j['note'] as int?) ?? toneNote).clamp(0, 11);
    toneOctave = ((j['octave'] as int?) ?? toneOctave).clamp(2, 6);
  }

  /// Saves everything with the score (none without one).
  VoidCallback? _save;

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
  final List<Take> takes = [];
  final _recorder = TakeRecorder();
  String? _recordingTo;
  final _playback = Sound();

  /// The take playing, if any.
  Take? playingTake;

  /// Plays page buttons' pitches.
  final _piano = Sound();

  void setReferencePitch(int value) {
    referencePitch = value.clamp(415, 466);
    _toneChanged();
  }

  void setToneNote(int note) {
    toneNote = note;
    _toneChanged();
  }

  void setToneOctave(int octave) {
    toneOctave = octave.clamp(2, 6);
    _toneChanged();
  }

  void _toneChanged() {
    // A playing tone glides to the new pitch without stopping.
    _tone.frequency = toneHz;
    notifyListeners();
    _save?.call();
  }

  void toggleTone() {
    tonePlaying = !tonePlaying;
    tonePlaying ? unawaited(_tone.play(toneHz)) : _tone.stop();
    notifyListeners();
  }

  /// Opens the output and makes the tone, so Play tone sounds at once.
  Future<void> prepareTone() => _tone.prepare();

  /// Start tuner / Stop tuner: the microphone stays on, with the popover
  /// closed too, until stopped.
  void toggleTuner() => unawaited(listen(!listening));

  /// Turns the tuner's microphone on (starting from no note heard) or off.
  Future<void> listen(bool on) async {
    if (on == listening) return;
    if (!on) {
      listening = false;
      await _ear.stop();
      notifyListeners();
      return;
    }
    heardNote = '–';
    heardCents = 0;
    heardHz = null;
    final ok = await _ear.start(_heard);
    listening = ok;
    micDenied = !ok && Sound.available;
    notifyListeners();
  }

  void _heard(double? hz) {
    if (hz == null) return;
    final n = noteOf(hz, a4: referencePitch.toDouble());
    heardHz = hz;
    heardNote = n.name;
    heardCents = n.cents;
    notifyListeners();
  }

  void toggleRecording() {
    if (recording case final length?) {
      _clock?.cancel();
      final path = _recordingTo;
      takes.insert(0, (name: nextTakeName(takes), length: length, path: path));
      recording = null;
      _recordingTo = null;
      unawaited(
        _recorder.stop().then((_) {
          if (scoreId case final id?) PracticeStore.save(id, this);
        }),
      );
    } else {
      recording = Duration.zero;
      _clock = Timer.periodic(const Duration(seconds: 1), (_) {
        recording = recording! + const Duration(seconds: 1);
        notifyListeners();
      });
      if (scoreId case final id? when AppStorage.persistent) {
        final path = PracticeStore.newTakePath(id);
        _recordingTo = path;
        unawaited(
          _recorder.start(path).then((ok) {
            if (!ok) {
              _recordingTo = null;
              micDenied = true;
              notifyListeners();
            }
          }),
        );
      }
    }
    notifyListeners();
  }

  /// Plays [take], or stops it if it's the one playing.
  void playTake(Take take) {
    if (playingTake == take) {
      playingTake = null;
      unawaited(_playback.stop());
    } else if (take.path case final p?) {
      playingTake = take;
      unawaited(_playFile(p));
    }
    notifyListeners();
  }

  Future<void> _playFile(String path) async {
    final player = _playback.player;
    if (player == null) return;
    try {
      await player.setFilePath(path);
      await player.play();
    } on Object {
      // Missing file.
    }
    playingTake = null;
    notifyListeners();
  }

  void deleteTake(Take take) {
    takes.remove(take);
    if (scoreId case final id?) PracticeStore.deleteTake(id, this, take);
    notifyListeners();
  }

  /// Plays [note] ("C4", "F♯5"), for a page button's pitch.
  void playNote(String note) {
    final m = RegExp(r'^([A-G])(♯?)(\d)$').firstMatch(note);
    if (m != null) {
      const steps = {'C': 0, 'D': 2, 'E': 4, 'F': 5, 'G': 7, 'A': 9, 'B': 11};
      final midi =
          12 * (int.parse(m[3]!) + 1) + steps[m[1]]! + (m[2]!.isEmpty ? 0 : 1);
      unawaited(
        _piano.playBytes(
          pianoNote(midiHz(midi, a4: referencePitch.toDouble())),
        ),
      );
    }
  }

  @override
  void dispose() {
    metronome.dispose();
    track.dispose();
    _clock?.cancel();
    if (recording != null) unawaited(_recorder.stop());
    unawaited(_recorder.dispose());
    unawaited(_ear.dispose());
    unawaited(_tone.dispose());
    unawaited(_piano.dispose());
    unawaited(_playback.dispose());
    super.dispose();
  }
}

/// "1:42" for a take or the running recording.
String formatDuration(Duration d) =>
    '${d.inMinutes}:${(d.inSeconds % 60).toString().padLeft(2, '0')}';

/// Linking a track: a file next to the score, or the sample without one.
extension LinkTrack on PracticeTools {
  /// [fileTypeLabel] names audio files in the system file picker.
  Future<void> linkTrack({required String fileTypeLabel}) async {
    if (scoreId case final id? when AppStorage.persistent) {
      await PracticeStore.pickTrack(id, this, fileTypeLabel: fileTypeLabel);
    } else {
      track.link();
    }
  }
}
