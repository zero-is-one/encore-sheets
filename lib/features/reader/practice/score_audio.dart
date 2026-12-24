import 'dart:async';
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:record/record.dart';

import '../../../core/storage/pending_files.dart';
import '../../../core/unsaved_work.dart';
import 'audio/mic.dart';
import 'audio_library.dart';
import 'audio_track.dart';
import 'take.dart';

export 'take.dart';

/// Something on the score to play: a library track ([libraryId]) or one
/// of the score's own takes ([take]).
typedef AudioSource = ({
  String key,
  String name,
  Duration length,
  String? path,
  String? libraryId,
  Take? take,
});

/// A score's audio: its tracks (from the shared [library]) and its takes,
/// one of them loaded in the [player], and recording new takes. [scoreId]
/// null is the sample (an in-memory library and sample takes).
class ScoreAudio extends ChangeNotifier {
  ScoreAudio({
    this.scoreId,
    AudioLibrary? library,
    @visibleForTesting TakeRecorder? recorder,
  }) : library = library ?? AudioLibrary.sample(),
       _recorder = recorder ?? TakeRecorder() {
    player.addListener(notifyListeners);
    this.library.addListener(_libraryChanged);
    PendingFiles.shared.addListener(filesArrived);
    _recorder.onState = _recorderState;
  }

  final int? scoreId;
  final AudioLibrary library;
  final player = AudioTrack(sample: false);

  /// Saves the score's audio (set by the practice tools).
  VoidCallback? onSaved;

  /// Starts a new take's file, or null to record nothing (the sample).
  String? Function()? newTakePath;

  /// Deletes a take's file.
  void Function(Take take)? deleteFile;

  /// Puts a deleted take back once this has closed: where the score is
  /// open now, or in what's saved for it.
  void Function(Take take, int at, List<PageCue> cues)? putBackClosed;

  final List<Take> takes = [];

  /// The files of the [takes] that aren't here (still on their way from a
  /// backup, or lost): kept and saved with the rest, but not among the
  /// [sources].
  final Set<String> awayTakes = {};

  /// Lists the [awayTakes] whose files have come.
  void filesArrived() {
    if (awayTakes.isEmpty && player.failedPath == null) return;
    awayTakes.removeWhere((path) => File(path).existsSync());
    if (current == null && !_released) ensureCurrent();
    notifyListeners();
  }

  /// Each source's learnt page turns, by [AudioSource.key] (the loaded
  /// one's live in the player).
  final Map<String, List<PageCue>> cueMap = {};

  /// The loaded source's key.
  String? currentKey;

  int get _score => scoreId ?? 0;

  List<AudioSource> get sources => [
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

  AudioSource? get current {
    for (final s in sources) {
      if (s.key == currentKey) return s;
    }
    return null;
  }

  /// The learnt page turns for [key].
  List<PageCue> cuesFor(String key) =>
      key == currentKey ? [...player.cues] : [...?cueMap[key]];

  /// Replaces every source's learnt page turns.
  void setCues(Map<String, List<PageCue>> cues) {
    cueMap
      ..clear()
      ..addAll(cues);
    player.cues
      ..clear()
      ..addAll(cues[currentKey] ?? const []);
    notifyListeners();
  }

  /// Loads [s] into the player (the one loaded keeps its page turns).
  void choose(AudioSource s) {
    if (s.key == currentKey && player.linked) {
      if (player.failedPath != null) unawaited(player.retry());
      return;
    }
    if (currentKey case final k?) cueMap[k] = [...player.cues];
    currentKey = s.key;
    final id = s.libraryId;
    unawaited(
      player
          .load(
            file: s.path,
            title: s.name,
            length: s.length,
            cues: cueMap[s.key] ?? const [],
          )
          .then((loaded) {
            if (!loaded) return;
            if (id != null && player.length > Duration.zero) {
              library.setLength(id, player.length);
            }
          }),
    );
    onSaved?.call();
    notifyListeners();
  }

  /// The previous ([d] −1) or next (+1) source, round the end.
  void step(int d) {
    final all = sources;
    if (all.isEmpty) return;
    final i = all.indexWhere((s) => s.key == currentKey);
    choose(all[(i + d) % all.length]);
  }

  /// Loads the saved or first source when the loaded one has gone.
  void ensureCurrent({String? preferred}) {
    final all = sources;
    if (all.isEmpty) {
      currentKey = null;
      player.unlink();
      return;
    }
    if (current != null && player.linked) return;
    final pick = all.firstWhere(
      (s) => s.key == preferred,
      orElse: () => all.first,
    );
    currentKey = null;
    choose(pick);
  }

  void _libraryChanged() {
    if (currentKey?.startsWith('lib:') ?? false) {
      if (current == null) {
        currentKey = null;
        ensureCurrent();
      } else if (current!.name != player.name) {
        player.name = current!.name;
      }
    }
    notifyListeners();
  }

  // Recording.
  Duration? recording;
  bool micDenied = false;
  Timer? _clock;
  final TakeRecorder _recorder;
  String? _recordingTo;
  bool _closed = false;

  /// The microphone is being opened: [toggleRecording] waits for it.
  bool get startingRecording => _startingRecording;
  bool _startingRecording = false;

  /// Starts a take, or stops and keeps the one being recorded. False when
  /// the microphone can't be used: nothing is recorded then. A second tap
  /// while the microphone opens changes nothing.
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
      takes.insert(0, take);
      recording = null;
      _recordingTo = null;
      if (take.path == null) {
        if (current == null) ensureCurrent();
      } else {
        _finishing = _recorder
            .stop()
            .then((_) => _takeWritten(take))
            .whenComplete(_finished);
      }
      notifyListeners();
    } else {
      player.pause();
      micDenied = false;
      recording = Duration.zero;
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
    _clock = Timer.periodic(const Duration(seconds: 1), (_) {
      recording = recording! + const Duration(seconds: 1);
      notifyListeners();
    });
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
    onSaved?.call();
    if (_closed) return;
    final key = takeKey(take);
    // Picked while it was still being written.
    final tooSoon = currentKey == key && player.path == null;
    if (tooSoon) currentKey = null;
    if (current == null) ensureCurrent(preferred: key);
    notifyListeners();
  }

  /// The recorder is yet to be stopped ([keepRecording]).
  bool _stillRecording = false;

  /// Ends a recording under way because the score is closing, and keeps
  /// the take (returned; null when nothing was being recorded).
  Take? keepRecording() {
    final length = recording;
    final path = _recordingTo;
    recording = null;
    _recordingTo = null;
    _clock?.cancel();
    if (length == null || path == null) return null;
    _stillRecording = true;
    final take = (name: nextTakeName(takes), length: length, path: path);
    takes.insert(0, take);
    return take;
  }

  /// Renames [s] (for a library track, everywhere it's used).
  void rename(AudioSource s, String name) {
    final n = name.trim();
    if (n.isEmpty) return;
    if (s.libraryId case final id?) return library.rename(id, n);
    final t = s.take!;
    final i = takes.indexOf(t);
    if (i < 0) return;
    final renamed = (name: n, length: t.length, path: t.path);
    takes[i] = renamed;
    if (s.key == currentKey) player.name = n;
    _rekey(s.key, takeKey(renamed));
    onSaved?.call();
    notifyListeners();
  }

  /// Takes [s] off this score: a track stays in the library; a take is
  /// deleted. A take's file waits [undoFor] first, and the callback
  /// returned puts the take back until then (null for a track).
  VoidCallback? removeFromScore(
    AudioSource s, {
    Duration undoFor = Duration.zero,
  }) {
    if (!audioEditable) return null;
    // The loaded one's are in the player.
    final cues = cuesFor(s.key);
    cueMap.remove(s.key);
    final take = s.take;
    final at = take == null ? -1 : takes.indexOf(take);
    if (s.libraryId case final id?) {
      library.detach(id, _score);
    } else {
      takes.remove(take);
    }
    if (s.key == currentKey) {
      currentKey = null;
      ensureCurrent();
    }
    onSaved?.call();
    notifyListeners();
    if (take == null || s.libraryId != null) return null;
    // Undone, or the file deleted: whichever comes first.
    var settled = false;
    void finish() {
      if (settled) return;
      settled = true;
      deleteFile?.call(take);
    }

    if (undoFor == Duration.zero) {
      finish();
      return null;
    }
    Timer(undoFor, finish);
    return () {
      if (settled) return;
      settled = true;
      _closed ? putBackClosed?.call(take, at, cues) : putBack(take, at, cues);
    };
  }

  /// Puts a deleted [take] back at [at], with its page turns.
  void putBack(Take take, int at, List<PageCue> cues) {
    takes.insert(at.clamp(0, takes.length), take);
    if (cues.isNotEmpty) cueMap[takeKey(take)] = cues;
    if (current == null) ensureCurrent();
    onSaved?.call();
    notifyListeners();
  }

  /// Saves take [s] to the library, so other scores can use it; returns
  /// its library id.
  String saveToLibrary(AudioSource s) {
    if (s.libraryId case final id?) return id;
    final t = s.take!;
    final a = library.adopt(
      name: t.name,
      file: t.path == null ? null : AudioLibrary.relative(t.path!),
      length: t.length,
      scores: {_score},
      fromTake: true,
    );
    takes.remove(t);
    _rekey(s.key, 'lib:${a.id}');
    onSaved?.call();
    notifyListeners();
    return a.id;
  }

  /// Puts [s] on [others] as well as this score (saving a take to the
  /// library first).
  void useWith(AudioSource s, Set<int> others) {
    final id = saveToLibrary(s);
    library.setScores(id, {...others, _score});
  }

  /// Adds library tracks [ids] to this score, loading the first if
  /// nothing is loaded.
  void addFromLibrary(Iterable<String> ids) {
    for (final id in ids) {
      library.attach(id, _score);
    }
    if (current == null && ids.isNotEmpty) {
      ensureCurrent(preferred: 'lib:${ids.first}');
    }
    onSaved?.call();
  }

  /// Loads newly added library track [id].
  void added(String id) {
    if (currentKey case final k?) cueMap[k] = [...player.cues];
    currentKey = null;
    ensureCurrent(preferred: 'lib:$id');
  }

  void _rekey(String from, String to) {
    if (cueMap.remove(from) case final c?) cueMap[to] = c;
    if (currentKey == from) currentKey = to;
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
      ..removeListener(notifyListeners)
      ..onSaved = null
      ..onCue = null;
    return player;
  }

  @override
  void dispose() {
    _closed = true;
    library.removeListener(_libraryChanged);
    PendingFiles.shared.removeListener(filesArrived);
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
