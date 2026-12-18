part of 'audio_library.dart';

/// Deleting tracks no score uses. The files aren't erased at once: they
/// move to `deleted-audio`, beside the library folder (so not in its
/// backups or sync), until [DeletedAudio.finish], and [DeletedAudio.undo]
/// moves them back.
extension AudioLibraryDelete on AudioLibrary {
  static Directory? get _heldDir {
    final root = AppStorage.root;
    return root == null
        ? null
        : Directory(
            '${root.parent.path}${Platform.pathSeparator}deleted-audio',
          );
  }

  /// The tracks and saved takes no score uses, the scores in the Trash
  /// included. Also not one whose file a score's practice settings still
  /// name (it joins that score again when opened), nor one whose file is
  /// on its way from a backup.
  Future<List<LibraryAudio>> unused() async {
    final here = _scoresHere();
    final spare = _offScores(here);
    if (spare.isEmpty || !persistent || !AppStorage.persistent) return spare;
    final named = <String>{};
    for (final (i, id) in here.indexed) {
      // Read here, a few at a time, so the app stays smooth meanwhile.
      if (i % 25 == 24) await Future<void>.delayed(Duration.zero);
      final doc = AppStorage.read('practice/$id');
      for (final m in [doc?['track'], ...?(doc?['takes'] as List?)]) {
        if (m case {'path': final String path}) named.add(path);
      }
    }
    // Looked up again: a track may have been put on a score meanwhile.
    return [
      for (final a in _offScores(_scoresHere()))
        if (!named.contains(a.file)) a,
    ];
  }

  static Set<int> _scoresHere() => {
    for (final s in Library.shared.scores) s.id,
    for (final t in Library.shared.trash) t.score.id,
  };

  /// What's on none of the scores [here], nor on one shared for a session.
  List<LibraryAudio> _offScores(Set<int> here) {
    bool used(LibraryAudio a) =>
        PendingFiles.shared.contains(a.file) ||
        a.scores.any(
          (id) =>
              here.contains(id) ||
              (id < 0 && SharedScores.shared.scoreById(id) != null),
        );
    final files = {
      for (final a in _items)
        if (used(a)) ?a.file,
    };
    return [
      for (final a in _items)
        if (!used(a) && !files.contains(a.file)) a,
    ];
  }

  /// Deletes those of [ids] that are [unused]; one whose file can't be
  /// moved now (it's playing) stays.
  Future<DeletedAudio> deleteUnused(Set<String> ids) async {
    final gone = <_Gone>[];
    final spare = await unused();
    for (final (i, a) in [..._items].indexed) {
      if (!ids.contains(a.id) || !spare.contains(a)) continue;
      File? held;
      final path = a.path;
      if (path != null &&
          a.file!.startsWith('audio/') &&
          File(path).existsSync()) {
        held = _heldFile(a);
        if (!_move(File(path), held)) continue;
      }
      gone.add((index: i, audio: a, held: held));
    }
    if (gone.isNotEmpty) {
      _items.removeWhere((a) => gone.any((g) => g.audio == a));
      _save();
    }
    return DeletedAudio._(this, gone);
  }

  static File _heldFile(LibraryAudio a) => File(
    '${_heldDir!.path}${Platform.pathSeparator}'
    '${a.id}.${a.file!.split('.').last}',
  );

  static bool _move(File from, File to) {
    try {
      to.parent.createSync(recursive: true);
      from.renameSync(to.path);
      return true;
    } on FileSystemException catch (e) {
      debugPrint('Could not move ${from.path}: $e');
      return false;
    }
  }

  static void _erase(File f) {
    try {
      if (f.existsSync()) f.deleteSync();
    } on FileSystemException catch (e) {
      debugPrint('Could not delete ${f.path}: $e');
    }
  }

  /// What was still held when the app closed: a file of a track that's
  /// still listed (the app closed before that was saved) goes back, the
  /// rest is erased.
  void _settleHeld() {
    final dir = _heldDir;
    if (dir == null || AppStorage.readOnly || !dir.existsSync()) return;
    try {
      for (final f in dir.listSync().whereType<File>()) {
        final a = byId(f.uri.pathSegments.last.split('.').first);
        final path = a?.path;
        if (path != null && !File(path).existsSync()) {
          _move(f, File(path));
        } else {
          _erase(f);
        }
      }
    } on FileSystemException catch (e) {
      debugPrint('Could not read ${dir.path}: $e');
    }
  }
}

typedef _Gone = ({int index, LibraryAudio audio, File? held});

/// Tracks just deleted: [undo] brings them back until [finish] erases
/// their files.
class DeletedAudio {
  DeletedAudio._(this._library, this._gone);

  final AudioLibrary _library;
  final List<_Gone> _gone;
  bool _over = false;

  int get count => _gone.length;

  void undo() {
    if (_over) return;
    _over = true;
    for (final (:index, :audio, :held) in _gone) {
      if (_library.byId(audio.id) != null) continue;
      if (held != null && !AudioLibraryDelete._move(held, File(audio.path!))) {
        continue;
      }
      _library._items.insert(math.min(index, _library._items.length), audio);
    }
    _library._save();
  }

  void finish() {
    if (_over) return;
    _over = true;
    for (final g in _gone) {
      if (g.held case final f?) AudioLibraryDelete._erase(f);
    }
  }
}
