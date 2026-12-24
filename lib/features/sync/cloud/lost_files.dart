import '../../../core/models/score_section.dart';
import '../engine/items/page_layout.dart' show missingFile;
import '../model/snapshot.dart';
import 'cloud_folder.dart';

/// Which scores and blank papers had which PDF before the folder lost it,
/// by uid: one found again under another name is still theirs, on a device
/// that never had it too. Kept in the folder's `library.json`
/// ([CloudFolder.lost]).
class LostFiles {
  LostFiles([Map<String, FileRef>? files]) : files = files ?? {};

  factory LostFiles.fromJson(Object? j) => LostFiles({
    if (j is Map)
      for (final e in j.entries)
        if (e.value case final Map<Object?, Object?> ref)
          '${e.key}': FileRef.fromJson(ref.cast()),
  });

  final Map<String, FileRef> files;

  /// Whether the file with [hash] is one of them.
  bool has(String hash) => files.values.any((f) => f.hash == hash);

  /// [snap] with the files that [index] hasn't got taken out of its scores
  /// and papers, which still name them ([missingFile]): that side is missing
  /// them, so a device that has them sends them again, and none waits for one
  /// that can't come.
  Snapshot takeOut(Snapshot snap, FolderIndex index) {
    bool lost(Object? data, String key) {
      final ref = FileRef.inData(data, key);
      return ref != null && !index.files.containsKey(ref.hash);
    }

    for (final s in [...snap.scores.values]) {
      final parts = {...s.sections};
      for (final (section, key) in const [
        (ScoreSection.document, 'pdf'),
        (ScoreSection.audio, 'file'),
      ]) {
        final v = parts[section];
        if (v == null || !lost(v.data, key)) continue;
        if (key == 'pdf') files[s.uid] = s.pdf!;
        parts[section] = SectionValue(
          at: v.at,
          data: _named(v.data! as Map, key, missingFile),
        );
        snap.scores[s.uid] = s.copyWith(sections: parts);
      }
    }
    for (final p in [...snap.papers.values]) {
      if (!lost(p.data, 'pdf')) continue;
      files[p.uid] = p.pdf!;
      snap.papers[p.uid] = SideGroup(
        uid: p.uid,
        name: p.name,
        at: p.at,
        data: _named(p.data, 'pdf', missingFile),
        records: p.records,
      );
    }
    return snap;
  }

  /// [data] with what's under [from] under [to].
  static Map<String, Object?> _named(
    Map<Object?, Object?> data,
    String from,
    String to,
  ) => {for (final e in data.entries) e.key == from ? to : '${e.key}': e.value};

  /// Gives those that [index] has again back to [snap].
  void putBack(Snapshot snap, FolderIndex index) {
    for (final MapEntry(key: uid, value: ref) in files.entries) {
      if (!index.files.containsKey(ref.hash) || !_without(snap, uid)) continue;
      if (snap.scores[uid] case final s?) {
        final v = s.sections[ScoreSection.document]!;
        snap.scores[uid] = s.copyWith(
          sections: {
            ...s.sections,
            ScoreSection.document: SectionValue(
              at: v.at,
              data: {..._unnamed(v.data! as Map), 'pdf': ref.toJson()},
            ),
          },
        );
      } else if (snap.papers[uid] case final p?) {
        snap.papers[uid] = SideGroup(
          uid: uid,
          name: p.name,
          at: p.at,
          data: {..._unnamed(p.data), 'pdf': ref.toJson()},
          records: p.records,
        );
      }
    }
  }

  static Map<String, Object?> _unnamed(Map<Object?, Object?> data) =>
      {...data.cast<String, Object?>()}..remove(missingFile);

  /// Forgets those whose score or paper is gone from [snap] or has a PDF
  /// again.
  void settle(Snapshot snap) =>
      files.removeWhere((uid, _) => !_without(snap, uid));

  /// Whether [uid] is a score or paper in [snap] without its PDF.
  static bool _without(Snapshot snap, String uid) {
    if (snap.scores[uid] case final s?) {
      return s.sections[ScoreSection.document]?.data is Map && s.pdf == null;
    }
    final p = snap.papers[uid];
    return p != null && p.pdf == null;
  }

  Map<String, Object?> toJson() => {
    for (final e in files.entries) e.key: e.value.toJson(),
  };
}
