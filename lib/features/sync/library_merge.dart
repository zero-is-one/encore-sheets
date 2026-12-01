import 'dart:convert';

import 'package:crypto/crypto.dart';

/// One score or setlist as sync sees it: its permanent [uid], when it was
/// last edited and (if deleted) when, the fields that sync ([data]: a
/// score's details and marks, or a setlist with its scores as uids), and
/// for a score a fingerprint of its PDF.
class SyncItem {
  const SyncItem({
    required this.uid,
    required this.updatedAt,
    this.deletedAt,
    this.data = const {},
    this.pdf,
  });

  factory SyncItem.fromJson(String uid, Map<String, Object?> j) => SyncItem(
    uid: uid,
    updatedAt:
        DateTime.tryParse(j['updatedAt'] as String? ?? '')?.toUtc() ??
        DateTime.utc(1970),
    deletedAt: DateTime.tryParse(j['deletedAt'] as String? ?? '')?.toUtc(),
    data: ((j['data'] as Map?) ?? const {}).cast(),
    pdf: j['pdf'] as String?,
  );

  final String uid;
  final DateTime updatedAt;
  final DateTime? deletedAt;
  final Map<String, Object?> data;
  final String? pdf;

  bool get deleted => deletedAt != null;

  /// When this version came about: the deletion, or the last edit.
  DateTime get stamp => deletedAt ?? updatedAt;

  /// Same for any two versions with the same content (whatever the
  /// times).
  String get contentKey => deleted
      ? 'deleted'
      : sha1
            .convert(utf8.encode(jsonEncode([_canonical(data), pdf])))
            .toString();

  SyncItem copyWith({
    DateTime? updatedAt,
    String? pdf,
    bool clearPdf = false,
  }) => SyncItem(
    uid: uid,
    updatedAt: updatedAt ?? this.updatedAt,
    deletedAt: deletedAt,
    data: data,
    pdf: clearPdf ? null : pdf ?? this.pdf,
  );

  Map<String, Object?> toJson() => {
    'updatedAt': updatedAt.toUtc().toIso8601String(),
    if (deletedAt case final d?) 'deletedAt': d.toUtc().toIso8601String(),
    if (!deleted) 'data': data,
    if (pdf != null) 'pdf': pdf,
  };
}

/// [value] with every map's keys sorted, so equal content encodes alike.
Object? _canonical(Object? value) => switch (value) {
  final Map<Object?, Object?> m => {
    for (final k in m.keys.map((k) => '$k').toList()..sort())
      k: _canonical(m[k]),
  },
  final List<Object?> l => [for (final x in l) _canonical(x)],
  _ => value,
};

/// Every score, setlist and library (deleted ones too) of one library, by
/// uid. (A manifest written before libraries existed has none.)
class SyncManifest {
  SyncManifest({
    Map<String, SyncItem>? scores,
    Map<String, SyncItem>? setlists,
    Map<String, SyncItem>? libraries,
  }) : scores = scores ?? {},
       setlists = setlists ?? {},
       libraries = libraries ?? {};

  factory SyncManifest.fromJson(Map<String, Object?> j) {
    Map<String, SyncItem> items(Object? m) => {
      for (final e in ((m as Map?) ?? const {}).entries)
        e.key as String: SyncItem.fromJson(
          e.key as String,
          (e.value as Map).cast(),
        ),
    };
    return SyncManifest(
      scores: items(j['scores']),
      setlists: items(j['setlists']),
      libraries: items(j['libraries']),
    );
  }

  /// Format name and version written to the remote manifest.
  static const format = 'encore-sync';
  static const version = 2;

  final Map<String, SyncItem> scores;
  final Map<String, SyncItem> setlists;
  final Map<String, SyncItem> libraries;

  Map<String, Object?> toJson() => {
    'format': format,
    'version': version,
    'scores': {for (final e in scores.entries) e.key: e.value.toJson()},
    'setlists': {for (final e in setlists.entries) e.key: e.value.toJson()},
    'libraries': {for (final e in libraries.entries) e.key: e.value.toJson()},
  };
}

/// What merging two libraries means for each side.
class MergePlan {
  /// The merged library: what the remote should hold afterwards.
  final SyncManifest merged = SyncManifest();

  /// Remote versions to put in this library (new, changed, or brought
  /// back from the Trash).
  final List<SyncItem> applyScores = [];
  final List<SyncItem> applySetlists = [];
  final List<SyncItem> applyLibraries = [];

  /// Deleted on the other side after the last edit here: scores go to
  /// the Trash, setlists and libraries are removed.
  final List<SyncItem> trashScores = [];
  final List<SyncItem> deleteSetlists = [];
  final List<SyncItem> deleteLibraries = [];

  /// Score uids whose remote PDF this library needs.
  final List<String> downloadPdfs = [];

  /// Score uids whose PDF here the remote needs.
  final List<String> uploadPdfs = [];

  /// The merged library differs from what the remote had.
  bool remoteChanged = false;

  bool get localChanged =>
      applyScores.isNotEmpty ||
      applySetlists.isNotEmpty ||
      trashScores.isNotEmpty ||
      deleteSetlists.isNotEmpty ||
      applyLibraries.isNotEmpty ||
      deleteLibraries.isNotEmpty;
}

/// Merges [local] with [remote], item by item (by uid): items only one
/// side has are kept; for an item both have, the newer version wins (a
/// deletion counts from when it happened). Equal times fall back to the
/// content, so both devices pick the same winner. Without [sendPdfs] no
/// PDF is uploaded and the merged items keep the remote's PDF.
MergePlan mergeLibraries(
  SyncManifest local,
  SyncManifest remote, {
  bool sendPdfs = true,
}) {
  final plan = MergePlan();
  _mergeKind(
    local.scores,
    remote.scores,
    plan,
    merged: plan.merged.scores,
    apply: plan.applyScores,
    delete: plan.trashScores,
    scores: true,
    sendPdfs: sendPdfs,
  );
  _mergeKind(
    local.setlists,
    remote.setlists,
    plan,
    merged: plan.merged.setlists,
    apply: plan.applySetlists,
    delete: plan.deleteSetlists,
    sendPdfs: sendPdfs,
  );
  _mergeKind(
    local.libraries,
    remote.libraries,
    plan,
    merged: plan.merged.libraries,
    apply: plan.applyLibraries,
    delete: plan.deleteLibraries,
    sendPdfs: sendPdfs,
  );
  return plan;
}

/// Merges one kind of item into [merged], adding the remote versions this
/// side takes to [apply] and its deletions to [delete]. Only [scores]
/// have PDFs.
void _mergeKind(
  Map<String, SyncItem> local,
  Map<String, SyncItem> remote,
  MergePlan plan, {
  required Map<String, SyncItem> merged,
  required List<SyncItem> apply,
  required List<SyncItem> delete,
  required bool sendPdfs,
  bool scores = false,
}) {
  for (final uid in {...local.keys, ...remote.keys}) {
    final l = local[uid];
    final r = remote[uid];
    if (l != null && (r == null || _wins(l, r))) {
      // This side's version stands.
      var out = l;
      if (r != null && l.contentKey == r.contentKey) {
        final newest = l.updatedAt.isAfter(r.updatedAt)
            ? l.updatedAt
            : r.updatedAt;
        merged[uid] = r.copyWith(updatedAt: newest);
        if (newest != r.updatedAt) plan.remoteChanged = true;
        continue;
      }
      if (scores && !l.deleted && l.pdf != r?.pdf) {
        if (sendPdfs && l.pdf != null) {
          plan.uploadPdfs.add(uid);
        } else {
          out = l.copyWith(pdf: r?.pdf, clearPdf: r?.pdf == null);
        }
      }
      merged[uid] = out;
      plan.remoteChanged = true;
    } else if (r != null) {
      // The remote's version wins.
      merged[uid] = r;
      if (l != null && l.contentKey == r.contentKey) continue;
      if (r.deleted) {
        if (l != null && !l.deleted) delete.add(r);
        continue;
      }
      apply.add(r);
      if (scores && r.pdf != null && r.pdf != l?.pdf) {
        plan.downloadPdfs.add(uid);
      }
    }
  }
}

/// Whether [a] beats [b]: newer, or on a tie the larger content key.
bool _wins(SyncItem a, SyncItem b) {
  final c = a.stamp.compareTo(b.stamp);
  if (c != 0) return c > 0;
  return a.contentKey.compareTo(b.contentKey) >= 0;
}

/// What an item looked like at the last sync: its content key and
/// updatedAt.
typedef SyncBase = ({String key, DateTime updatedAt});

/// Uids in [items] whose content changed since [base] without their
/// updatedAt moving on (edits made outside the library, such as marks):
/// they count as edited now.
List<String> untrackedEdits(
  Map<String, SyncItem> items,
  Map<String, SyncBase> base,
) => [
  for (final i in items.values)
    if (base[i.uid] case final b?
        when !i.deleted &&
            !i.updatedAt.isAfter(b.updatedAt) &&
            i.contentKey != b.key)
      i.uid,
];
