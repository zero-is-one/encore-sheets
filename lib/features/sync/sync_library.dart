import '../../core/library/library.dart';
import '../../core/models/music_library.dart';
import '../../core/models/score.dart';
import '../../core/models/setlist.dart';
import 'library_merge.dart';

/// Fields kept on each device, left out of what syncs.
const _localScoreFields = {
  'id',
  'file',
  'openedAt',
  'annotated',
  'uid',
  'updatedAt',
};
const _localSetlistFields = {'id', 'uid', 'updatedAt', 'playedAt', 'scoreIds'};

DateTime _utc(DateTime? t) => (t ?? DateTime.utc(1970)).toUtc();

/// What syncs of score [s]: its details and [marks] (bookmarks, links…).
Map<String, Object?> scoreSyncData(Score s, Map<String, Object?> marks) => {
  for (final e in s.toJson().entries)
    if (!_localScoreFields.contains(e.key)) e.key: e.value,
  'marks': marks,
};

/// What syncs of setlist [l], its scores given by uid.
Map<String, Object?> setlistSyncData(Setlist l, Library lib) => {
  for (final e in l.toJson().entries)
    if (!_localSetlistFields.contains(e.key)) e.key: e.value,
  'scores': [for (final id in l.scoreIds) ?lib.tryById(id)?.uid],
};

/// The manifest of [lib]: every score (with [marks] and a [pdf]
/// fingerprint), every setlist, and the deleted ones. Items never edited
/// since uids began count as edited when added, or [legacyTime].
SyncManifest manifestOf(
  Library lib, {
  required Map<String, Object?> Function(int id) marks,
  required String? Function(Score s) pdf,
  DateTime? legacyTime,
}) {
  DateTime edited(DateTime? at, DateTime? added) =>
      _utc(at ?? legacyTime ?? added);
  SyncItem score(Score s, {DateTime? deletedAt}) => SyncItem(
    uid: s.uid,
    updatedAt: edited(s.updatedAt, s.addedAt),
    deletedAt: deletedAt?.toUtc(),
    data: scoreSyncData(s, marks(s.id)),
    // An item shows its parent's PDF, which syncs with the parent.
    pdf: s.isItem ? null : pdf(s),
  );
  final m = SyncManifest();
  for (final e in lib.erasedScores.entries) {
    m.scores[e.key] = SyncItem(
      uid: e.key,
      updatedAt: _utc(e.value),
      deletedAt: _utc(e.value),
    );
  }
  for (final t in lib.trash) {
    m.scores[t.score.uid] = score(t.score, deletedAt: t.deletedAt);
  }
  for (final s in lib.scores) {
    m.scores[s.uid] = score(s);
  }
  for (final e in lib.deletedSetlists.entries) {
    m.setlists[e.key] = SyncItem(
      uid: e.key,
      updatedAt: _utc(e.value),
      deletedAt: _utc(e.value),
    );
  }
  for (final l in lib.setlists) {
    m.setlists[l.uid] = SyncItem(
      uid: l.uid,
      updatedAt: edited(l.updatedAt, null),
      data: setlistSyncData(l, lib),
    );
  }
  for (final e in lib.deletedLibraries.entries) {
    m.libraries[e.key] = SyncItem(
      uid: e.key,
      updatedAt: _utc(e.value),
      deletedAt: _utc(e.value),
    );
  }
  for (final l in lib.libraries) {
    m.libraries[l.uid] = SyncItem(
      uid: l.uid,
      updatedAt: edited(l.updatedAt, null),
      data: {'name': l.name},
    );
  }
  return m;
}

/// Score [item] as a score of this library under local [id], keeping the
/// local-only fields of [local] (the version it replaces, if any).
Score scoreFromSync(SyncItem item, int id, {Score? local, String? file}) {
  final s = Score.fromJson({
    ...item.data,
    'id': id,
    'uid': item.uid,
    'updatedAt': item.updatedAt.toIso8601String(),
    'file': file ?? local?.file,
    'openedAt': local?.openedAt?.toIso8601String(),
    'annotated': local?.annotated ?? false,
  });
  return s;
}

/// The marks in score [item] (empty if none).
Map<String, Object?> marksFromSync(SyncItem item) =>
    ((item.data['marks'] as Map?) ?? const {}).cast();

/// Setlist [item] for [lib], its score uids turned into local ids (scores
/// this library doesn't have are left out).
Setlist setlistFromSync(SyncItem item, Library lib) {
  final uids = [...?(item.data['scores'] as List?)?.cast<String>()];
  return Setlist.fromJson({
    ...item.data,
    'id': 'synced',
    'uid': item.uid,
    'updatedAt': item.updatedAt.toIso8601String(),
    'scoreIds': [for (final u in uids) ?lib.scoreByUid(u)?.id],
  });
}

/// Applies [plan]'s local changes to [lib]: scores first (so setlists
/// can find them), then setlists, then saves. [pdfFile] gives the
/// library-relative file of each score's downloaded PDF (null: none was
/// downloaded); [marks] saves a score's marks. Scores new to this library
/// without a PDF are skipped, except items (which show their parent's).
/// Returns how many items changed.
int applyPlan(
  MergePlan plan,
  Library lib, {
  required String? Function(SyncItem item, int localId) pdfFile,
  required void Function(int localId, Map<String, Object?> marks) marks,
}) {
  var changed = 0;
  for (final item in plan.applyLibraries) {
    lib.putSyncedLibrary(
      MusicLibrary(
        uid: item.uid,
        name: item.data['name'] as String? ?? '',
        updatedAt: item.updatedAt,
      ),
    );
    changed++;
  }
  for (final item in plan.deleteLibraries) {
    lib.deleteSyncedLibrary(item.uid, item.stamp);
    changed++;
  }
  for (final item in plan.applyScores) {
    final local = lib.scoreByUid(item.uid);
    final id = local?.id ?? lib.nextScoreId;
    final file = pdfFile(item, id);
    final isItem = (item.data['parent'] as String? ?? '').isNotEmpty;
    if (local == null && file == null && !isItem) continue;
    lib.putSyncedScore(scoreFromSync(item, id, local: local, file: file));
    marks(id, marksFromSync(item));
    if (file != null) Library.bumpRevision(id);
    changed++;
  }
  for (final item in plan.trashScores) {
    lib.trashSyncedScore(item.uid, item.stamp);
    changed++;
  }
  for (final item in plan.applySetlists) {
    lib.putSyncedSetlist(setlistFromSync(item, lib));
    changed++;
  }
  for (final item in plan.deleteSetlists) {
    lib.deleteSyncedSetlist(item.uid, item.stamp);
    changed++;
  }
  if (changed > 0) lib.syncApplied();
  return changed;
}
