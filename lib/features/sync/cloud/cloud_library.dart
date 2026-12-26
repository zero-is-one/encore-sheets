import 'dart:convert';
import 'dart:typed_data';

import '../engine/records.dart';
import '../model/snapshot.dart';
import 'cloud_folder.dart';
import 'lost_files.dart';

/// Why a folder can't be synced with.
enum FolderProblem {
  /// It has files but no library: not a sync folder.
  notSyncFolder,

  /// A newer app version wrote it.
  newerVersion,
}

class FolderError implements Exception {
  const FolderError(this.problem);

  final FolderProblem problem;

  @override
  String toString() => 'FolderError: ${problem.name}';
}

/// The folder's `library.json`: its library and file index. Throws a
/// [FolderError] when it isn't one this app can read.
({Snapshot snapshot, FolderIndex index, LostFiles lost}) parseLibrary(
  Uint8List bytes,
) {
  final j = (jsonDecode(utf8.decode(bytes)) as Map).cast<String, Object?>();
  if (j['format'] != CloudFolder.format) {
    throw const FolderError(FolderProblem.notSyncFolder);
  }
  if ((j['version'] as int? ?? 0) > Snapshot.version) {
    throw const FolderError(FolderProblem.newerVersion);
  }
  final snapshot = Snapshot.fromJson(
    ((j['library'] as Map?) ?? const {}).cast(),
  );
  // Earlier versions of the app left records of items that aren't there.
  redateAll(snapshot);
  return (
    snapshot: snapshot,
    index: FolderIndex.fromJson(((j['index'] as Map?) ?? const {}).cast()),
    lost: LostFiles.fromJson(j[CloudFolder.lost]),
  );
}
