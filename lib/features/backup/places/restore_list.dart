import 'dart:convert';
import 'dart:io';

import '../../../core/storage/app_storage.dart';
import 'backup_folder.dart';
import 'backup_place.dart';
import 'restore_source.dart';
import 'restore_swap.dart';

/// What a restore still has to do, kept in `backup-restore.json` beside
/// the library folder.
class RestoreList {
  const RestoreList({
    required this.from,
    required this.files,
    required this.bytes,
    required this.left,
    this.stale = const [],
    this.renamed = const {},
  });

  factory RestoreList.fromJson(Map<String, Object?> j) => RestoreList(
    from: whereFromJson(j['from']),
    files: j['files']! as int,
    bytes: j['bytes']! as int,
    left: [
      for (final f in (j['left']! as List).cast<Map<Object?, Object?>>())
        if (safe(f['p']! as String))
          (
            path: f['p']! as String,
            hash: f['h']! as String,
            size: f['s']! as int,
          ),
    ],
    stale: staleFrom(j['stale']) ?? const [],
    renamed: ((j['renamed'] as Map?) ?? const {}).cast(),
  );

  /// Where the files come from.
  final BackupWhere? from;

  /// How many files the library has, and their size, those here included.
  final int files;
  final int bytes;

  /// The files still to download.
  final List<BackupFile> left;

  /// PDFs of the replaced library still to be deleted, once closed.
  final List<StaleFile> stale;

  /// The files that took another name, since one of [stale] has theirs.
  final Map<String, String> renamed;

  Map<String, Object?> toJson() => {
    if (from case final w?) 'from': whereToJson(w),
    'files': files,
    'bytes': bytes,
    'left': [
      for (final f in left) {'p': f.path, 'h': f.hash, 's': f.size},
    ],
    if (stale.isNotEmpty) 'stale': staleToJson(stale),
    if (renamed.isNotEmpty) 'renamed': renamed,
  };

  static List<StaleFile>? staleFrom(Object? json) => json is! List
      ? null
      : [
          for (final f in json.cast<Map<Object?, Object?>>())
            if (safe(f['p']! as String))
              (
                path: f['p']! as String,
                size: f['s']! as int,
                modified: f['m']! as int,
              ),
        ];

  static List<Object?> staleToJson(List<StaleFile> files) => [
    for (final f in files) {'p': f.path, 's': f.size, 'm': f.modified},
  ];

  /// A path from a backup that stays inside the library folder.
  static bool safe(String path) =>
      path.isNotEmpty &&
      !path.startsWith('/') &&
      !path.contains(r'\') &&
      !path.contains(':') &&
      !path.split('/').contains('..');

  static File get _file => File(
    '${AppStorage.root!.parent.path}${Platform.pathSeparator}'
    'backup-restore.json',
  );

  /// What was written last; null when there's nothing, or it can't be read.
  static Map<String, Object?>? read() {
    try {
      if (!_file.existsSync()) return null;
      return (jsonDecode(_file.readAsStringSync()) as Map).cast();
    } on Object {
      return null;
    }
  }

  /// Whether a restore still to take files from [from] may take them from
  /// [where]: any place will do while [from] is out of reach
  /// ([RestoreSource.find]).
  static bool mayTake(BackupWhere? from, BackupWhere where) =>
      from != null && (from == where || !RestoreSource.reaches(from));

  /// Whether files are still to come from [where], also for the library a
  /// restore that wasn't finished was replacing.
  static bool waitsFor(BackupWhere where) {
    var j = read();
    while (j != null) {
      if (mayTake(whereFromJson(j['from']), where) &&
          ((j['left'] as List?)?.isNotEmpty ?? false)) {
        return true;
      }
      j = (j['was'] as Map?)?.cast();
    }
    return false;
  }

  /// Written whole or not at all; null deletes it.
  static void write(Map<String, Object?>? j) {
    if (j == null) {
      if (_file.existsSync()) _file.deleteSync();
      return;
    }
    File('${_file.path}.tmp')
      ..writeAsStringSync(jsonEncode(j), flush: true)
      ..renameSync(_file.path);
  }
}
