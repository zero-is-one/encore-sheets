import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:record/record.dart' show RecordState;

import '../../../core/audio/audio_engine.dart';
import '../../../core/audio/live_tone.dart';
import '../../../core/storage/app_storage.dart';
import 'audio/mic.dart';
import 'audio/pitch.dart';
import 'audio/wav.dart';
import 'audio_library.dart';
import 'audio_track.dart';
import 'instrument_key.dart';
import 'metronome.dart';
import 'practice_store.dart';
import 'practice_tool.dart';
import 'score_audio.dart';
import 'tuning.dart';

export 'audio_library.dart';
export 'audio_track.dart';
export 'metronome.dart';
export 'practice_tool.dart';
export 'score_audio.dart';

/// State of the reader's practice tools ([metronome], tuner, tone and the
/// score's [audio]), passing on their changes. Owned by the reader, so a
/// running metronome, recording or audio keeps going while the popover is
/// closed. With [scoreId] (a saved library), the score's audio and the
/// metronome, tuner and player settings are kept with that score. The
/// reference tone starts on the tonic of [key] (the score's key signature,
/// "B♭ major") until one is picked. The tuner and tone name notes for the
/// player's [instrumentKey]. [carried] is audio still playing on from
/// the score before (see [handOnPlaying]).
class PracticeTools extends ChangeNotifier {
  PracticeTools({
    this.scoreId,
    String key = '',
    AudioTrack? carried,
    @visibleForTesting PitchListener? ear,
  }) : _ear = ear ?? PitchListener(),
       audio = scoreId != null && AppStorage.persistent
           ? ScoreAudio(scoreId: scoreId, library: AudioLibrary.shared)
           : ScoreAudio() {
    if (tonicOf(key) case final note?) toneNote = note;
    _ear.onState = _earState;
    metronome.addListener(notifyListeners);
    instrumentKey.addListener(_instrumentChanged);
    audio.addListener(_audioChanged);
    if (carried != null) _adopt(carried);
    _newest = this;
    if (scoreId case final id? when AppStorage.persistent) {
      _open[id] = this;
      _save = () => PracticeStore.save(id, this);
      audio
        ..newTakePath = (() => PracticeStore.newTakePath(id))
        ..deleteFile = PracticeStore.deleteTakeFile
        ..putBackClosed = (r) => switch (_open[id]?.audio) {
          final open? => open.putBack(r),
          null => PracticeStore.putBackTake(id, r),
        };
      freshMetronome = metronome.toJson();
      freshTuner = tunerJson();
      PracticeStore.load(id, this);
      audio.onSaved = _save;
      track.onSaved = _save;
      metronome.onSettingsChanged = _save;
    } else {
      audio.takes.addAll(const [
        (
          name: 'Recording 1',
          length: Duration(minutes: 1, seconds: 42),
          path: null,
        ),
        (name: 'Recording 2', length: Duration(seconds: 58), path: null),
        (
          name: 'Recording 3',
          length: Duration(minutes: 2, seconds: 10),
          path: null,
        ),
      ]);
      audio
        ..cueMap['lib:${AudioLibrary.sampleId}'] = [...AudioTrack.sampleCues]
        ..tickSomething();
    }
  }

  /// The tools of each score open in a reader, by score id, so a change
  /// made elsewhere (an AI assistant) reaches the live settings instead of
  /// being overwritten by their next save.
  static final _open = <int, PracticeTools>{};

  /// The tools of score [id], if a reader has it open.
  static PracticeTools? openFor(int id) => _open[id];

  /// Another library is in place (a restore): the tools open on scores of
  /// the old one save nothing any more, nor delete a take's file.
  static void letGo() {
    for (final t in _open.values) {
      t
        .._save = null
        ..track.onSaved = null
        ..metronome.onSettingsChanged = null
        ..audio.onSaved = null
        ..audio.deleteFile = null
        ..audio.putBackClosed = null;
    }
    _open.clear();
  }

  final int? scoreId;
  final metronome = Metronome();

  /// The metronome and tuner settings these started with, before those saved
  /// with the score.
  Map<String, Object?> freshMetronome = const {};
  Map<String, Object?> freshTuner = const {};

  /// The score's audio, and recording.
  final ScoreAudio audio;

  /// The player, with the ticked audio.
  AudioTrack get track => audio.player;

  /// The tool picked in the popover's rail.
  PracticeTool get selected => selection.value;

  /// [selected], for what follows only that.
  final selection = ValueNotifier(PracticeTool.metronome);

  void select(PracticeTool tool) {
    if (tool == selected) return;
    selection.value = tool;
    notifyListeners();
  }

  /// [tool] is running: the metronome or the audio playing, the tuner
  /// listening, the tone sounding, or a recording being made.
  bool isRunning(PracticeTool tool) => switch (tool) {
    PracticeTool.metronome => metronome.running,
    PracticeTool.tuner => listening,
    PracticeTool.tone => tonePlaying,
    PracticeTool.audio => audio.recording != null || trackPlaying,
    PracticeTool.notes => false,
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

  /// Audio still playing from an earlier score, set to keep playing
  /// across scores. It only plays: it saves nothing here and turns no
  /// pages. It's let go once it stops, or when this score's own audio
  /// plays.
  AudioTrack? carried;

  /// The playing audio to hand to the next score's tools, if it keeps
  /// playing across scores (taken from these, which are about to close).
  AudioTrack? handOnPlaying() {
    if (carried case final c?) {
      c.removeListener(_carriedChanged);
      carried = null;
      return c;
    }
    if (!audio.released && track.playing && track.keepPlayingAcrossScores) {
      return audio.releasePlayer();
    }
    return null;
  }

  /// The tools made last, so a reader replaced by another can hand its
  /// playing audio on to the new one's (made before the old one closes).
  static PracticeTools? _newest;

  /// Plays [t] on here as the [carried] audio (let go if it's stopped).
  void _adopt(AudioTrack t) {
    if (!t.playing) return t.dispose();
    stopCarried();
    carried = t..addListener(_carriedChanged);
    notifyListeners();
  }

  /// Stops the [carried] audio.
  void stopCarried() {
    final c = carried;
    if (c == null) return;
    carried = null;
    c
      ..removeListener(_carriedChanged)
      ..pause();
    // Not from inside its own notification.
    scheduleMicrotask(c.dispose);
    notifyListeners();
  }

  void _carriedChanged() {
    // Paused by a call, it goes on after it.
    final c = carried;
    if (c == null || c.playing || c.heldBySystem) return notifyListeners();
    stopCarried();
  }

  void _audioChanged() {
    // This score's own audio takes over from what was carried on.
    if (track.playing) stopCarried();
    notifyListeners();
  }

  bool get trackPlaying => track.playing || carried != null;

  /// The name of what's playing: the [carried] audio, else the score's.
  String get playingName => carried?.name ?? track.name ?? '';

  /// Plays or pauses the ticked audio (Space in its panel, the "Play/pause
  /// audio" pedal binding); [carried] audio stops.
  void toggleTrack() => carried != null ? stopCarried() : track.toggle();

  /// Pauses whatever audio is playing.
  void pauseTrack() {
    stopCarried();
    track.pause();
  }

  /// Passes a page turn on to the player, which learns it while playing
  /// (see [AudioTrackLoopAndCues.addCue]); [page] is 1-based.
  void addCue(int page) => track.addCue(page);

  /// Audio is playing and set to keep the reader on this score.
  bool get holdsScore => track.playing && track.stayOnScore;

  /// Tuning A4 =: A4's pitch in Hz for this score's tuner, tone, piano and
  /// page buttons' pitches. A score without one starts on the last one set
  /// in any score ([Tuning.last]).
  late int referencePitch = scoreId != null && AppStorage.persistent
      ? Tuning.last
      : Tuning.standard;

  /// [referencePitch] was picked for this score, not just started on.
  bool _tuned = false;

  /// The note the tuner last heard, as it sounds (a MIDI number; null
  /// before anything is heard).
  int? heardMidi;
  int heardCents = 0;
  double? heardHz;

  /// The microphone is on for the tuner; [micDenied] if it couldn't be.
  bool listening = false;
  bool micDenied = false;
  final PitchListener _ear;
  Timer? _earLost;

  /// What the tuner was last asked to be: its microphone takes a moment.
  bool _earWanted = false;
  bool _disposed = false;

  /// The note heard, as the player's music writes it: "D4" for a sounding
  /// C4 on an instrument in B♭, or just "C" on one in C. A dash before
  /// anything is heard.
  String get heardNote => switch (heardMidi) {
    null => '–',
    final midi when instrumentKey.isConcert => noteNames[midi % 12],
    final midi => noteWithOctave(midi + instrumentKey.writtenAbove),
  };

  /// The note heard as it sounds ("C4"), where [heardNote] differs.
  String? get heardSounding => switch (heardMidi) {
    final midi? when !instrumentKey.isConcert => noteWithOctave(midi),
    _ => null,
  };

  /// Note (index into [noteNames]) and octave of the reference tone, as
  /// the player's music writes it. So is the score's key, whose tonic it
  /// starts on.
  int toneNote = 9;
  int toneOctave = 4;
  bool tonePlaying = false;
  late final _tone = LiveTone()
    ..onLost = () {
      tonePlaying = false;
      notifyListeners();
    };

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

  /// Tuner settings saved with a score, as JSON. The standard tuning is
  /// marked when it was picked: sync takes it for none set otherwise.
  Map<String, Object?> tunerJson() => {
    'reference': referencePitch,
    'note': toneNote,
    'octave': toneOctave,
    if (_tuned && referencePitch == Tuning.standard) 'set': true,
  };

  /// Restores settings saved by [tunerJson].
  void restoreTuner(Map<String, Object?> j) {
    referencePitch = Tuning.clamp((j['reference'] as int?) ?? referencePitch);
    _tuned = j['set'] == true;
    toneNote = ((j['note'] as int?) ?? toneNote).clamp(0, 11);
    toneOctave = ((j['octave'] as int?) ?? toneOctave).clamp(2, 6);
    // Sync can change them while the tone plays.
    _tone.frequency = toneHz;
  }

  /// Saves everything with the score (none without one).
  VoidCallback? _save;

  /// Takes in what was saved for the score behind these tools (sync), so
  /// their next save doesn't put the old settings back.
  void reload() {
    if (scoreId case final id? when AppStorage.persistent) {
      PracticeStore.reload(id, this);
      notifyListeners();
    }
  }

  /// "A4" for the reference tone, as the player's music writes it.
  String get toneName => '${noteNames[toneNote]}$toneOctave';

  /// The reference tone's note as it sounds (a MIDI number).
  int get _toneMidi =>
      12 * (toneOctave + 1) + toneNote - instrumentKey.writtenAbove;

  /// The reference tone as it sounds ("G3"), where [toneName] differs.
  String? get toneSounding =>
      instrumentKey.isConcert ? null : noteWithOctave(_toneMidi);

  /// Frequency of the reference tone in Hz, from [referencePitch] (A4).
  double get toneHz => midiHz(_toneMidi, a4: referencePitch.toDouble());

  /// Plays page buttons' pitches.
  PlayingSound? _note;

  void setReferencePitch(int value) {
    referencePitch = Tuning.clamp(value);
    _tuned = true;
    // Scores without a tuning of their own start on it.
    if (scoreId != null) Tuning.setLast(referencePitch);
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

  /// The heard note is named anew, and a playing tone glides to what its
  /// note sounds now.
  void _instrumentChanged() {
    _tone.frequency = toneHz;
    notifyListeners();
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
  void toggleTuner() => unawaited(listen(!_earWanted));

  /// Turns the tuner's microphone on (starting from no note heard) or off.
  Future<void> listen(bool on) async {
    if (on == _earWanted) return;
    _earWanted = on;
    _earLost?.cancel();
    if (!on) {
      listening = false;
      await _ear.stop();
      if (!_disposed) notifyListeners();
      return;
    }
    heardMidi = null;
    heardCents = 0;
    heardHz = null;
    final ok = await _ear.start(_heard);
    // Turned off again, or closed, while the microphone opened.
    if (!_earWanted || _disposed) return;
    listening = _earWanted = ok;
    micDenied = !ok && AudioEngine.available;
    notifyListeners();
  }

  /// The microphone paused or ended by itself (a call, unplugged): the
  /// tuner stops too, unless it soon goes on.
  void _earState(RecordState state) {
    _earLost?.cancel();
    if (!listening || state == RecordState.record) return;
    _earLost = Timer(
      state == RecordState.pause ? Mic.goesOnWithin : Duration.zero,
      () => unawaited(listen(false)),
    );
  }

  void _heard(double? hz) {
    if (hz == null || _disposed) return;
    final n = noteOf(hz, a4: referencePitch.toDouble());
    heardHz = hz;
    heardMidi = n.midi;
    heardCents = n.cents;
    notifyListeners();
  }

  /// Plays [note] ("C4", "F♯5", "Bb3"), for a page button's pitch.
  void playNote(String note) {
    if (midiOfNote(note) case final midi?) {
      unawaited(_playNote(midiHz(midi, a4: referencePitch.toDouble())));
    }
  }

  Future<void> _playNote(double hz) async {
    final e = AudioEngine.shared;
    final note = await e.load(('note', hz), () => pianoNote(hz));
    if (note == null || _disposed) return;
    // One at a time.
    e.fadeOut(_note, const Duration(milliseconds: 30));
    _note = e.play(note);
  }

  @override
  void dispose() {
    _disposed = true;
    _earLost?.cancel();
    if (audio.keepRecording() case (final take, final start)) {
      final other = _open[scoreId];
      if (other == null || other == this) {
        audio.addTake(take, start);
        _save?.call();
      } else {
        // The score is open again already, in the reader replacing this
        // one: the recording is that one's to keep.
        other.audio.addTake(take, start);
        other._save?.call();
      }
    }
    if (_open[scoreId] == this) _open.remove(scoreId);
    instrumentKey.removeListener(_instrumentChanged);
    metronome.dispose();
    selection.dispose();
    // Replaced by another score's reader: audio that keeps playing
    // across scores goes on in its tools; closing the reader stops it.
    if (_newest == this) _newest = null;
    if (handOnPlaying() case final t?) {
      final next = _newest;
      next == null ? t.dispose() : next._adopt(t);
    }
    audio.dispose();
    unawaited(_ear.dispose());
    unawaited(_tone.dispose());
    AudioEngine.shared.fadeOut(_note, const Duration(milliseconds: 30));
    super.dispose();
  }
}

/// "1:42" for audio or the running recording.
String formatDuration(Duration d) =>
    '${d.inMinutes}:${(d.inSeconds % 60).toString().padLeft(2, '0')}';

/// Importing audio files: copied into the audio library and put on this
/// score (a stand-in without storage).
extension ImportAudioFiles on PracticeTools {
  /// [fileTypeLabel] names audio files in the system file picker.
  Future<void> importAudio({required String fileTypeLabel}) async {
    if (!audioEditable) return;
    if (scoreId case final id? when AppStorage.persistent) {
      await PracticeStore.pickAudio(id, this, fileTypeLabel: fileTypeLabel);
    } else {
      final a = audio.library.adopt(
        name: 'Recording ${audio.library.items.length + 1}',
        file: null,
        length: AudioTrack.sampleLength,
        scores: {0},
      );
      audio.addFromLibrary([a.id]);
    }
  }
}
