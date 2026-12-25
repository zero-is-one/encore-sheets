import 'dart:async';
import 'dart:io';

import 'package:clock/clock.dart';
import 'package:material_ui/material_ui.dart';
import 'package:record/record.dart';

import '../../../core/storage/pending_files.dart';
import '../../../core/unsaved_work.dart';
import 'audio/mic.dart';
import 'audio_library.dart';
import 'audio_track.dart';
import 'removed_take.dart';
import 'saved_loop.dart';
import 'take.dart';

export 'removed_take.dart';
export 'saved_loop.dart';
export 'take.dart';

part 'score_audio_list.dart';
part 'score_audio_mix.dart';

/// Something on the score to play: audio from the library ([libraryId]) or
/// one of the score's own recordings ([take]).
typedef AudioSource = ({
  String key,
  String name,
  Duration length,
  String? path,
  String? libraryId,
  Take? take,
});

/// A score's audio: what's imported (from the shared [library]) and what's
/// recorded, the [ticked] of it loaded in the [player] together or one
/// after another, and recording more, also while the rest plays. [scoreId]
/// null is the sample (an in-memory library and sample recordings).
class ScoreAudio extends ChangeNotifier {
  ScoreAudio({
    this.scoreId,
    AudioLibrary? library,
    @visibleForTesting TakeRecorder? recorder,
    @visibleForTesting AudioTrack? player,
  }) : library = library ?? AudioLibrary.sample(),
       player = player ?? AudioTrack(),
       _recorder = recorder ?? TakeRecorder() {
    this.player
      ..addListener(_playerChanged)
      ..onLength = _lengthKnown;
    this.library.addListener(_onLibrary);
    PendingFiles.shared.addListener(_onFiles);
    _recorder.onState = _recorderState;
  }

  final int? scoreId;
  final AudioLibrary library;
  final AudioTrack player;

  /// The listeners, kept to be removed again: an extension's method makes a
  /// new closure each time it's named.
  late final VoidCallback _onLibrary = _libraryChanged;
  late final VoidCallback _onFiles = filesArrived;

  /// Saves the score's audio (set by the practice tools).
  VoidCallback? onSaved;

  /// Starts a new recording's file, or null to record nothing (the sample).
  String? Function()? newTakePath;

  /// Deletes a recording's file.
  void Function(Take take)? deleteFile;

  /// Puts a deleted recording back once this has closed: where the score is
  /// open now, or in what's saved for it.
  void Function(RemovedTake removed)? putBackClosed;

  final List<Take> takes = [];

  /// The files of the [takes] that aren't here (still on their way from a
  /// backup, or lost): kept and saved with the rest, but not among the
  /// [sources].
  final Set<String> awayTakes = {};

  /// The files that came after they couldn't be loaded: each is tried again
  /// once.
  final Set<String> _retried = {};

  /// The recordings whose files are still being completed.
  final Set<Take> _writing = {};

  // The mix: see [ScoreAudioMix].

  /// The keys of what plays.
  final Set<String> ticked = {};

  /// Plays the [ticked] audio one after another, in the list's order.
  bool get inOrder => _inOrder;
  bool _inOrder = false;

  /// The list's order, by key. Any others come after.
  final List<String> order = [];

  /// How loud each plays, 0–1, where it isn't full.
  final Map<String, double> volumes = {};

  /// Where each recording made along with other audio begins beside it.
  final Map<String, Duration> starts = {};

  /// The passages kept to loop again.
  final List<SavedLoop> loops = [];

  /// Each source's learnt page turns, by [AudioSource.key]. The player's
  /// are these too.
  final Map<String, List<PageCue>> cueMap = {};

  int get _score => scoreId ?? 0;

  /// By where its file is in the library folder, which itself may move (an
  /// app update on iPad, a restore on another device).
  static String takeKey(Take t) => switch (t.path) {
    final p? => 'take:${AudioLibrary.relative(p)}',
    null => 'take:${t.name}',
  };

  /// A saved [key] as [takeKey] has it now: older ones hold the take's whole
  /// path, wherever the library folder was then.
  String keyNow(String key) {
    if (!key.startsWith('take:')) return key;
    String file(String path) => path.split(RegExp(r'[/\\]')).last;
    final name = file(key.substring(5));
    for (final t in takes) {
      if (t.path case final p? when file(p) == name) return takeKey(t);
    }
    return key;
  }

  /// Everything on the score, in the list's order.
  List<AudioSource> get sources {
    final all = <AudioSource>[
      for (final a in library.onScore(_score))
        (
          key: 'lib:${a.id}',
          name: a.name,
          length: a.length,
          path: a.path,
          libraryId: a.id,
          take: null,
        ),
      for (final t in takes)
        if (!awayTakes.contains(t.path))
          (
            key: takeKey(t),
            name: t.name,
            length: t.length,
            path: t.path,
            libraryId: null,
            take: t,
          ),
    ];
    final byKey = {for (final s in all) s.key: s};
    return [
      for (final key in {...order, ...byKey.keys}) ?byKey[key],
    ];
  }

  // Recording.
  Duration? recording;
  bool micDenied = false;
  Timer? _clock;
  final TakeRecorder _recorder;
  String? _recordingTo;
  bool _closed = false;

  /// How long the microphone has been open, and where the recording begins
  /// beside what plays (null while nothing has).
  Stopwatch? _open;
  Duration? _along;

  /// The microphone is being opened: [toggleRecording] waits for it.
  bool get startingRecording => _startingRecording;
  bool _startingRecording = false;

  /// Starts recording, or stops and keeps what was recorded. What plays
  /// goes on. False when the microphone can't be used: nothing is recorded
  /// then. A second tap while the microphone opens changes nothing.
  Future<bool> toggleRecording() async {
    if (!audioEditable) return false;
    if (_startingRecording) return true;
    if (recording case final length?) {
      _clock?.cancel();
      final take = (
        name: nextTakeName(takes),
        length: length,
        path: _recordingTo,
      );
      recording = null;
      _recordingTo = null;
      if (take.path == null) {
        addTake(take, _along);
      } else {
        _writing.add(take);
        addTake(take, _along);
        _finishing = _recorder
            .stop()
            .then((_) => _takeWritten(take))
            .whenComplete(_finished);
      }
    } else {
      micDenied = false;
      recording = Duration.zero;
      _along = null;
      _open = null;
      final path = _recordingTo = newTakePath?.call();
      notifyListeners();
      if (path == null) {
        _startClock();
        return true;
      }
      _startingRecording = true;
      final started = await _recorder.start(path);
      _startingRecording = false;
      if (!started) {
        // Stopped, or the score closed, while asking for the microphone.
        if (_recordingTo != path) return false;
        _clock?.cancel();
        recording = null;
        _recordingTo = null;
        micDenied = true;
        notifyListeners();
        return false;
      }
      // Only now is anything recorded: the system may have asked for the
      // microphone first.
      if (_recordingTo == path) {
        UnsavedWork.closers.add(finishRecording);
        _startClock();
      }
    }
    return true;
  }

  /// Counts the seconds recorded.
  void _startClock() {
    _open ??= clock.stopwatch()..start();
    _clock = Timer.periodic(const Duration(seconds: 1), (_) {
      recording = recording! + const Duration(seconds: 1);
      notifyListeners();
    });
  }

  /// Something plays while recording: what's recorded began that much
  /// earlier. Slowed down or sped up, the two can't be lined up.
  void _lineUp() {
    final open = _open;
    if (recording == null || open == null || _along != null) return;
    if (player.heardSpeed != 1) return;
    if (player.placeInMix case final at?) _along = at - open.elapsed;
  }

  void _playerChanged() {
    _lineUp();
    notifyListeners();
  }

  /// The recorder paused or ended by itself (a call, the microphone
  /// unplugged): the clock stops with it, and the take is finished unless
  /// it soon goes on.
  void _recorderState(RecordState state) {
    if (recording == null || _startingRecording) return;
    _clock?.cancel();
    switch (state) {
      case RecordState.record:
        _startClock();
      case RecordState.pause:
        _clock = Timer(Mic.goesOnWithin, () => unawaited(finishRecording()));
      case RecordState.stop:
        unawaited(finishRecording());
    }
  }

  /// The last take's file being completed, until it is.
  Future<void>? _finishing;

  void _finished() {
    _finishing = null;
    UnsavedWork.closers.remove(finishRecording);
  }

  /// The app is closing: stops and keeps the take being recorded, or waits
  /// for one just stopped. A recorder that doesn't answer in time holds up
  /// nothing else: its take is saved as it is.
  Future<void>? finishRecording() {
    if (recording != null && !_startingRecording) unawaited(toggleRecording());
    return _finishing?.timeout(
      const Duration(seconds: 2),
      onTimeout: () {
        if (!_closed) onSaved?.call();
      },
    );
  }

  /// [take]'s file is complete: only now can it be loaded.
  void _takeWritten(Take take) {
    _writing.remove(take);
    onSaved?.call();
    if (_closed) return;
    refresh();
    notifyListeners();
  }

  /// The recorder is yet to be stopped ([keepRecording]).
  bool _stillRecording = false;

  /// Ends a recording under way because the score is closing: what it is,
  /// and where it begins, for [addTake]. Null when nothing was being
  /// recorded.
  (Take, Duration?)? keepRecording() {
    final length = recording;
    final path = _recordingTo;
    recording = null;
    _recordingTo = null;
    _clock?.cancel();
    if (length == null || path == null) return null;
    _stillRecording = true;
    final take = (name: nextTakeName(takes), length: length, path: path);
    return (take, _along);
  }

  /// [releasePlayer] handed the player on: it's no longer this score's.
  bool get released => _released;
  bool _released = false;

  /// Hands the [player] on, still playing, to the next score's practice
  /// tools (Keep playing across scores): this score no longer listens to
  /// it, saves its settings or turns pages to its cues, and disposing this
  /// leaves it to its new owner.
  AudioTrack releasePlayer() {
    _released = true;
    player
      ..removeListener(_playerChanged)
      ..onSaved = null
      ..onLength = null
      ..onCue = null;
    return player;
  }

  void _notify() => notifyListeners();

  @override
  void dispose() {
    _closed = true;
    library.removeListener(_onLibrary);
    PendingFiles.shared.removeListener(_onFiles);
    if (!_released) player.dispose();
    _clock?.cancel();
    _recordingTo = null;
    // Stopped first, so a take under way is finished off in its file.
    if (_stillRecording) _finishing = _recorder.stop().whenComplete(_finished);
    unawaited(
      _finishing?.whenComplete(_recorder.dispose) ?? _recorder.dispose(),
    );
    super.dispose();
  }
}
