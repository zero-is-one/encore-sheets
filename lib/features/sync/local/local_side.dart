import 'dart:io';

import '../../../core/library/library.dart';
import '../../../core/storage/app_storage.dart';
import '../model/snapshot.dart';
import 'fingerprints.dart';
import 'library_snapshot.dart';
import 'score_sections.dart';
import 'stamp_sync.dart';

/// This device's side of a sync: its library as a [Snapshot], and its
/// files by content (to send them, or to reuse one it already has).
class LocalSide {
  LocalSide({Fingerprints? fingerprints})
    : fingerprints = fingerprints ?? Fingerprints.load();

  final Fingerprints fingerprints;

  /// Library files by hash ("scores/3.pdf"), filled by [snapshot].
  final Map<String, String> _paths = {};

  /// Reads the library ([onScore] hears progress).
  Future<Snapshot> snapshot({
    void Function(int done, int total)? onScore,
  }) async {
    await AppStorage.flush();
    _paths.clear();
    final reader = SectionReader(const StorageDocs(), (rel) async {
      final ref = await fingerprints.of(rel);
      if (ref != null) _paths.putIfAbsent(ref.hash, () => rel);
      return ref;
    }, StampMapper());
    final snap = await snapshotOf(Library.shared, reader, onScore: onScore);
    fingerprints.save();
    return snap;
  }

  /// This device's file with [hash], if it has one.
  File? file(String hash) {
    final rel = _paths[hash];
    if (rel == null) return null;
    final f = AppStorage.file(rel);
    return f.existsSync() ? f : null;
  }
}
