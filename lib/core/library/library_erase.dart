part of 'library.dart';

/// Deleting an erased score's files. One that can't be deleted now (Windows
/// keeps a file that's open, as the reader may have it) is noted down and
/// deleted at a later launch, so erasing never stops halfway.
extension _LibraryErase on Library {
  static const _leftDoc = 'files_to_erase';

  /// Deletes [s]'s PDF, its recordings (but those saved to the audio
  /// library) and its documents.
  void _eraseFiles(Score s) {
    if (!AppStorage.persistent || AppStorage.readOnly) return;
    final files = [
      if (s.file case final f? when !f.startsWith('asset:')) f,
      ..._recordingsOf(s.id),
    ];
    if (files.isNotEmpty) {
      // Tabs left lately keep their PDF open.
      Library.filesReplacing?.call();
      _delete(files);
    }
    for (final kind in ['marks', 'ink', 'score', 'practice', 'pages']) {
      AppStorage.remove('$kind/${s.id}');
    }
  }

  /// Tries again what couldn't be deleted when it was erased.
  void _eraseLeftFiles() {
    if (!AppStorage.persistent || AppStorage.readOnly) return;
    final left = _left;
    if (left.isEmpty) return;
    AppStorage.remove(_leftDoc);
    // A restore may have brought a score with such a file back.
    final used = {
      for (final s in _scores) ?s.file,
      for (final t in _trash) ?t.score.file,
      ..._audioLibraryFiles(),
    };
    _delete([
      for (final f in left)
        if (!used.contains(f)) f,
    ]);
  }

  static List<String> get _left => [
    ...?(AppStorage.read(_leftDoc)?['files'] as List?)?.cast<String>(),
  ];

  /// Deletes [files] (in the library folder), noting down those that stay.
  static void _delete(List<String> files) {
    final stuck = <String>[];
    for (final f in files) {
      try {
        final file = AppStorage.file(f);
        if (file.existsSync()) file.deleteSync();
        forgetReplaced(file);
      } on FileSystemException catch (e) {
        debugPrint('Could not delete $f yet: $e');
        stuck.add(f);
      }
    }
    if (stuck.isEmpty) return;
    AppStorage.write(_leftDoc, {
      'files': [
        ...{..._left, ...stuck},
      ],
    });
  }

  /// The files in score [id]'s own audio folder that no track of the audio
  /// library is.
  static List<String> _recordingsOf(int id) {
    final folder = 'audio/$id';
    final dir = Directory(AppStorage.file(folder).path);
    if (!dir.existsSync()) return const [];
    final saved = _audioLibraryFiles();
    return [
      for (final f in dir.listSync().whereType<File>())
        if ('$folder/${f.uri.pathSegments.last}' case final rel
            when !saved.contains(rel))
          rel,
    ];
  }

  /// The files of the audio library (`AudioLibrary`), as it saves them.
  static Set<String> _audioLibraryFiles() => {
    for (final a
        in (AppStorage.read('audio/library')?['items'] as List?) ?? const [])
      if (a case {'file': final String f}) f,
  };
}
