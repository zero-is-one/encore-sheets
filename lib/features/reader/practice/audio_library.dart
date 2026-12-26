import 'dart:io';
import 'dart:math' as math;

import 'package:file_selector/file_selector.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/library/library.dart';
import '../../../core/library/library_import.dart';
import '../../../core/storage/app_storage.dart';
import '../../../core/storage/pending_files.dart';
import '../../ensemble/shared/shared_scores.dart';
import 'audio_track.dart';

part 'audio_library_delete.dart';

/// One audio file in the [AudioLibrary], and the scores it's on.
class LibraryAudio {
  LibraryAudio({
    required this.id,
    required this.name,
    required this.file,
    required this.length,
    Set<int>? scores,
    this.fromTake = false,
  }) : scores = scores ?? {};

  factory LibraryAudio.fromJson(Map<String, Object?> j) => LibraryAudio(
    id: j['id']! as String,
    name: j['name'] as String? ?? 'Audio',
    file: j['file'] as String?,
    length: Duration(milliseconds: j['ms'] as int? ?? 0),
    scores: {for (final s in (j['scores'] as List?) ?? const []) s as int},
    fromTake: j['take'] as bool? ?? false,
  );

  final String id;
  String name;

  /// The file, relative to the app's storage; null for the sample.
  final String? file;
  Duration length;
  final Set<int> scores;

  /// Recorded in the app (a take saved to the library).
  final bool fromTake;

  /// The file's full path, when there is one.
  String? get path => file == null || !AppStorage.persistent
      ? null
      : AppStorage.file(file!).path;

  Map<String, Object?> toJson() => {
    'id': id,
    'name': name,
    'file': file,
    'ms': length.inMilliseconds,
    'scores': [...scores],
    if (fromTake) 'take': true,
  };
}

/// Every track and saved take, shared by all scores: one copy of each
/// file, on as many scores as it's added to. Kept in `audio/library`, the
/// files under `audio/library/`. Without storage (tests, the sample) it
/// lives in memory.
class AudioLibrary extends ChangeNotifier {
  AudioLibrary._({required this.persistent});

  /// An in-memory library holding the sample track on score [score], and
  /// a few more to add.
  factory AudioLibrary.sample({int score = 0}) {
    final l = AudioLibrary._(persistent: false);
    l._items.addAll([
      LibraryAudio(
        id: sampleId,
        name: AudioTrack.sampleName,
        file: null,
        length: AudioTrack.sampleLength,
        scores: {score},
      ),
      LibraryAudio(
        id: 'sample-accompaniment',
        name: 'Accompaniment',
        file: null,
        length: const Duration(minutes: 4, seconds: 12),
        scores: {score + 1, score + 2},
      ),
      LibraryAudio(
        id: 'sample-warmup',
        name: 'Warm-up',
        file: null,
        length: const Duration(minutes: 1, seconds: 20),
      ),
    ]);
    return l;
  }

  static const sampleId = 'sample';
  static const _doc = 'audio/library';

  static AudioLibrary? _shared;
  static String? _sharedRoot;

  /// The library in the app's storage (a fresh one whenever the storage
  /// moves, as tests do).
  static AudioLibrary get shared {
    final root = AppStorage.root?.path;
    if (_shared == null || _sharedRoot != root) {
      _sharedRoot = root;
      _shared = AudioLibrary._(persistent: true).._load();
    }
    return _shared!;
  }

  /// Reads [shared] again, after a restore replaced its file.
  static void reload() {
    if (_shared case final l? when _sharedRoot == AppStorage.root?.path) {
      l._items.clear();
      l
        .._load()
        .._rejoin()
        ..notifyListeners();
    }
  }

  /// A score window: takes what the main app saved since the last look, so
  /// a score opened next has its audio.
  static void reloadIfChanged() {
    final l = _shared;
    if (l == null || _sharedRoot != AppStorage.root?.path) return;
    // Not while it's being put in place: the next look has it.
    if (_savedMark() == l._seen || AppStorage.read(_doc) == null) return;
    reload();
  }

  /// Tells one save of the library's file from the next.
  static (DateTime, int)? _savedMark() {
    if (!AppStorage.persistent) return null;
    final s = AppStorage.file('$_doc.json').statSync();
    return (s.modified, s.size);
  }

  /// [_savedMark] when this was read.
  (DateTime, int)? _seen;

  final bool persistent;
  final _items = <LibraryAudio>[];

  List<LibraryAudio> get items => List.unmodifiable(_items);

  /// What's on score [score], in the order added.
  List<LibraryAudio> onScore(int score) => [
    for (final a in _items)
      if (a.scores.contains(score)) a,
  ];

  LibraryAudio? byId(String id) {
    for (final a in _items) {
      if (a.id == id) return a;
    }
    return null;
  }

  LibraryAudio? byFile(String file) {
    for (final a in _items) {
      if (a.file == file) return a;
    }
    return null;
  }

  void _load() {
    if (!AppStorage.persistent) return;
    // Before reading: what's saved meanwhile is looked at again.
    _seen = _savedMark();
    final j = AppStorage.read(_doc);
    for (final m in (j?['items'] as List?) ?? const []) {
      _items.add(LibraryAudio.fromJson((m as Map).cast()));
    }
    _settleHeld();
  }

  /// What a score window put on scores itself: tracks that came by sync and
  /// haven't been opened in the main app, whose saved library lacks them.
  final _joined = <(LibraryAudio, int)>{};

  /// The ids of those here, by the one they had before the main app put them
  /// in the library too.
  final Map<String, String> rejoined = {};

  /// Puts the [_joined] back after a [reload], while they're still the
  /// tracks of their scores.
  void _rejoin() {
    for (final (mine, score) in [..._joined]) {
      final track = AppStorage.read('practice/$score')?['track'] as Map?;
      final saved = byFile(mine.file!);
      if (saved != null && saved != mine) {
        if (saved.id != mine.id) rejoined[mine.id] = saved.id;
        _joined.remove((mine, score));
        // Else it's the library's from now on.
        if (!saved.scores.contains(score) && track?['path'] == mine.file) {
          saved.scores.add(score);
          _joined.add((saved, score));
        }
      } else if (track?['path'] != mine.file) {
        mine.scores.remove(score);
        _joined.remove((mine, score));
      } else if (saved == null) {
        _items.add(mine);
      }
    }
  }

  void _save() {
    if (persistent && AppStorage.persistent) {
      AppStorage.write(_doc, {
        'items': [for (final a in _items) a.toJson()],
      });
    }
    notifyListeners();
  }

  static String _newId() {
    final r = math.Random().nextInt(1 << 20).toRadixString(36);
    return '${DateTime.now().microsecondsSinceEpoch.toRadixString(36)}$r';
  }

  /// [path] relative to the app's storage, as the library keeps files.
  static String relative(String path) {
    final root = AppStorage.root?.path;
    return root != null && path.startsWith(root)
        ? path.substring(root.length + 1).replaceAll('\\', '/')
        : path;
  }

  /// Adds a file already in storage ([file], relative), without copying.
  LibraryAudio adopt({
    required String name,
    required String? file,
    required Duration length,
    Set<int>? scores,
    bool fromTake = false,
  }) {
    final a = LibraryAudio(
      id: _newId(),
      name: name,
      file: file,
      length: length,
      scores: scores,
      fromTake: fromTake,
    );
    _items.add(a);
    _save();
    return a;
  }

  /// Copies [picked] into the library and puts it on [score]. Throws
  /// [LibraryGone] when a restore puts another library in place meanwhile.
  Future<LibraryAudio> importFile(
    XFile picked, {
    required int score,
    String? fileName,
  }) async {
    fileName ??= picked.name;
    final name = fileName.replaceAll(RegExp(r'\.[^.]+$'), '');
    if (!persistent || !AppStorage.persistent) {
      return adopt(
        name: name,
        file: null,
        length: AudioTrack.sampleLength,
        scores: {score},
      );
    }
    final library = Library.shared;
    final bytes = await picked.readAsBytes();
    final ext = audioFileExtension(fileName);
    final id = _newId();
    final rel = 'audio/library/$id.$ext';
    final f = AppStorage.file(rel);
    await library.writeFile(() async {
      await f.parent.create(recursive: true);
      try {
        await f.writeAsBytes(bytes, flush: true);
      } on Object {
        // Not left behind half written.
        if (f.existsSync()) await f.delete();
        rethrow;
      }
    });
    library.checkInUse();
    final a = LibraryAudio(
      id: id,
      name: name,
      file: rel,
      length: Duration.zero,
      scores: {score},
    );
    _items.add(a);
    _save();
    return a;
  }

  void attach(String id, int score) {
    final a = byId(id);
    if (a == null || !a.scores.add(score)) return;
    if (AppStorage.readOnly && a.file != null) _joined.add((a, score));
    _save();
  }

  void detach(String id, int score) {
    if (byId(id)?.scores.remove(score) ?? false) _save();
  }

  /// Puts [id] on exactly [scores].
  void setScores(String id, Set<int> scores) {
    final a = byId(id);
    if (a == null) return;
    final off = a.scores.difference(scores);
    final on = scores.difference(a.scores);
    a.scores
      ..clear()
      ..addAll(scores);
    _save();
    off.forEach(_updateTrack(a));
    on.forEach(nameTrack);
  }

  void rename(String id, String name) {
    final a = byId(id);
    if (a == null || name.trim().isEmpty) return;
    a.name = name.trim();
    _save();
    a.scores.forEach(_updateTrack(a));
  }

  /// Keeps the `track` a score's saved practice settings name (what sync
  /// carries, see `PracticeStore`) in step when it's [a]: opening the score
  /// would otherwise bring back [a]'s old name, or [a] once it's off it.
  void Function(int score) _updateTrack(LibraryAudio a) => (score) {
    if (!persistent || !AppStorage.persistent || a.file == null) return;
    final doc = AppStorage.read('practice/$score');
    final track = doc?['track'] as Map?;
    if (track == null || track['path'] != a.file) return;
    final now = a.scores.contains(score)
        ? a
        : onScore(score).where((i) => i.file != null).firstOrNull;
    AppStorage.write('practice/$score', {
      ...doc!,
      'track': now == null
          ? null
          : {
              ...track.cast<String, Object?>(),
              'path': now.file,
              'name': now.name,
              'ms': now.length.inMilliseconds,
              if (now != a) ...{
                'volume': _volume(doc, now),
                'cues':
                    (doc['cues'] as Map?)?['lib:${now.id}'] ??
                    const <Object?>[],
              },
            },
    });
  };

  /// How loud [a] plays on the score of [doc].
  static num _volume(Map<String, Object?>? doc, LibraryAudio a) =>
      ((doc?['player'] as Map?)?['volumes'] as Map?)?['lib:${a.id}'] as num? ??
      1.0;

  /// Names [score]'s first track in its saved practice settings when they
  /// name none: sync carries it before the score is opened again.
  void nameTrack(int score) {
    if (!persistent || !AppStorage.persistent) return;
    final doc = AppStorage.read('practice/$score');
    final a = onScore(score).where((i) => i.file != null).firstOrNull;
    if (a == null || doc?['track'] != null) return;
    // As the audio player was left there, but for what plays in it.
    final player = (doc?['player'] as Map?)?.cast<String, Object?>();
    const settings = [
      'speed',
      'pitch',
      'cents',
      'keep',
      'stay',
      'turnPages',
      'loopOn',
    ];
    AppStorage.write('practice/$score', {
      ...?doc,
      'track': {
        'path': a.file,
        'name': a.name,
        'ms': a.length.inMilliseconds,
        for (final k in settings) k: ?player?[k],
        'volume': _volume(doc, a),
        'cues': (doc?['cues'] as Map?)?['lib:${a.id}'] ?? const <Object?>[],
      },
    });
  }

  /// Records the length the player found.
  void setLength(String id, Duration length) {
    final a = byId(id);
    if (a == null || a.length == length) return;
    a.length = length;
    _save();
  }
}

/// The extension a copy of the track [name] is kept under: its own, or m4a
/// when that isn't a plain one.
String audioFileExtension(String name) =>
    RegExp(r'\.([A-Za-z0-9]{1,8})$').firstMatch(name)?.group(1) ?? 'm4a';
