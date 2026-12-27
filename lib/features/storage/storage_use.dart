import 'dart:io';
import 'dart:isolate';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import '../../core/library/library.dart';
import '../../core/storage/app_storage.dart';
import '../../core/storage/disk_space.dart';
import '../backup/places/backup_places.dart';
import '../backup/places/backup_upload.dart';
import '../backup/places/place_drives.dart';
import '../backup/widgets/free_up_space.dart';

/// What takes space on the device, in the order Settings › Storage lists it.
enum StorageKind { scores, audio, backups, trash, cache }

/// Where to look, for the background isolate.
typedef _Places = ({
  String library,
  Set<String> trashed,
  String? backups,
  String? cache,
  bool cacheShared,
});

/// How much space everything the app keeps on this device takes, each file
/// counted once.
class StorageUse {
  StorageUse._();

  final Map<StorageKind, int> _bytes = {};

  /// The size of each audio file and each score's PDF, by its path in the
  /// library folder. (Not the PDFs of scores in the Trash.)
  final Map<String, int> audio = {};
  final Map<String, int> scores = {};

  int of(StorageKind kind) => _bytes[kind] ?? 0;

  int get total => _bytes.values.fold(0, (sum, n) => sum + n);

  /// Stands in for the system's cache folder (tests).
  @visibleForTesting
  static Directory? debugCache;

  /// Adds up the files in a background isolate.
  static Future<StorageUse> measure() async {
    final root = AppStorage.root;
    if (root == null) return StorageUse._();
    final live = {for (final s in Library.shared.scores) s.file};
    final places = (
      library: root.path,
      trashed: {
        for (final t in Library.shared.trash)
          if (t.score.file case final f? when !live.contains(f)) f,
      },
      backups: await _backups(root.path),
      cache: (await _cacheDir())?.path,
      cacheShared: _cacheShared,
    );
    return _walkAside(places);
  }

  static Future<StorageUse> _walkAside(_Places places) =>
      Isolate.run(() => _walk(places));

  /// The folder of the backups on this device; null when it's on another
  /// drive than the app's.
  static Future<String?> _backups(String library) async {
    try {
      final where = deviceBackups(BackupPlaces.shared);
      final at = (await PlaceDrives.deviceFolder(where.ref)).path;
      return DiskSpace.sameDrive(at, library) ? at : null;
    } on Object catch (e) {
      debugPrint('No backups folder: $e');
      return null;
    }
  }

  static Future<Directory?> _cacheDir() async {
    if (debugCache case final d?) return d;
    try {
      return await getTemporaryDirectory();
    } on Object {
      return null;
    }
  }

  /// The cache folder is every app's (Windows, Linux): only what's named
  /// as Encore's is counted and cleared.
  static bool get _cacheShared => Platform.isWindows || Platform.isLinux;

  static StorageUse _walk(_Places at) {
    final use = StorageUse._();
    final seen = <String>{};
    void add(StorageKind kind, int size) =>
        use._bytes[kind] = use.of(kind) + size;

    /// The size of every file in [dir] not seen before.
    void each(Directory dir, void Function(String path, int size) found) =>
        _files(dir, (path, size) {
          if (seen.add(_same(path))) found(path, size);
        });

    final library = Directory(at.library);
    each(library, (path, size) {
      final rel = path.substring(library.path.length + 1).replaceAll(r'\', '/');
      if (rel.startsWith('thumbs/')) {
        add(StorageKind.cache, size);
      } else if (isAudioFile(rel)) {
        add(StorageKind.audio, size);
        use.audio[rel] = size;
      } else if (at.trashed.contains(rel)) {
        add(StorageKind.trash, size);
      } else {
        add(StorageKind.scores, size);
        if (rel.toLowerCase().endsWith('.pdf')) use.scores[rel] = size;
      }
    });
    // Beside the library folder.
    for (final (name, kind) in const [
      ('ensemble', StorageKind.scores),
      ('earlier-versions', StorageKind.trash),
      ('drafts', StorageKind.scores),
      ('button-files', StorageKind.scores),
      ('snapshots', StorageKind.backups),
      ('damaged', StorageKind.backups),
    ]) {
      each(
        Directory('${library.parent.path}/$name'),
        (_, size) => add(kind, size),
      );
    }
    if (at.backups case final backups?) {
      // The folder may be one the user keeps other things in.
      for (final name in const ['files', 'backups']) {
        each(
          Directory('$backups/$name'),
          (_, size) => add(StorageKind.backups, size),
        );
      }
    }
    if (at.cache case final cache?) {
      for (final e in _cached(cache, shared: at.cacheShared)) {
        if (e is Directory) {
          each(e, (_, size) => add(StorageKind.cache, size));
        } else if (e is File && seen.add(_same(e.path))) {
          add(StorageKind.cache, _size(e));
        }
      }
    }
    return use;
  }

  /// [path] written one way, to know a file reached twice.
  static String _same(String path) {
    final p = path.replaceAll(r'\', '/');
    return Platform.isWindows ? p.toLowerCase() : p;
  }

  /// Every file under [dir]; a folder that can't be read is passed over.
  static void _files(Directory dir, void Function(String, int) found) {
    for (final e in _list(dir)) {
      if (e is Directory) {
        _files(e, found);
      } else if (e is File) {
        found(e.path, _size(e));
      }
    }
  }

  static List<FileSystemEntity> _list(Directory dir) {
    try {
      return dir.existsSync() ? dir.listSync(followLinks: false) : const [];
    } on FileSystemException {
      return const [];
    }
  }

  static int _size(File f) {
    try {
      return f.lengthSync();
    } on FileSystemException {
      // Deleted meanwhile.
      return 0;
    }
  }

  static List<FileSystemEntity> _cached(String dir, {required bool shared}) => [
    for (final e in _list(Directory(dir)))
      if (!shared ||
          RegExp('^encore[_-]')
              .hasMatch(e.path.replaceAll(r'\', '/').split('/').last))
        e,
  ];

  /// Deletes the generated sounds and page images. They're made again when
  /// needed.
  static Future<void> clearCache() async {
    final cache = (await _cacheDir())?.path;
    final root = AppStorage.root?.path;
    await _clearAside(cache, root == null ? null : '$root/thumbs');
  }

  static Future<void> _clearAside(String? cache, String? thumbs) {
    final shared = _cacheShared;
    return Isolate.run(() {
      for (final e in [
        if (cache != null) ..._cached(cache, shared: shared),
        if (thumbs != null) ..._list(Directory(thumbs)),
      ]) {
        try {
          e.deleteSync(recursive: true);
        } on FileSystemException {
          // In use: left for next time.
        }
      }
    });
  }
}
