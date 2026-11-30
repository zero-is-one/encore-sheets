import 'dart:io';
import 'dart:typed_data';

import '../../core/library/library.dart';
import '../../core/storage/app_storage.dart';
import '../../core/storage/backup.dart';
import '../reader/marks/score_marks.dart';
import '../share/score_package.dart';
import 'library_merge.dart';
import 'sync_library.dart';
import 'sync_state.dart';

/// The other side of a sync: a WebDAV folder, or a nearby device.
abstract class SyncPeer {
  /// The peer's library (null: it has none yet).
  Future<SyncManifest?> readManifest();

  /// The PDF of score [uid].
  Future<Uint8List> readPdf(String uid);

  /// Whether the merged library is written back (a folder: yes; a
  /// device merges for itself).
  bool get writable;

  /// Write the merged library even if nothing changed (a folder being
  /// migrated from an older format).
  bool get mustWrite => false;

  Future<void> writePdf(String uid, Uint8List bytes);
  Future<void> writeManifest(SyncManifest m);
}

/// What a sync did.
class SyncReport {
  const SyncReport({this.received = 0, this.sent = 0, this.note});

  /// Items changed on this device.
  final int received;

  /// Items changed on the other side (a folder only).
  final int sent;

  /// Something worth telling (e.g. an older sync folder was migrated).
  final String? note;

  String get summary {
    final parts = [
      if (received > 0)
        '$received ${received == 1 ? 'item' : 'items'} updated here',
      if (sent > 0) '$sent sent',
    ];
    final base = parts.isEmpty
        ? 'Already up to date'
        : 'Synced · ${parts.join(', ')}';
    return note == null ? base : '$base. $note';
  }
}

/// Merges this library with [peer]'s, item by item (see
/// [mergeLibraries]): takes the peer's newer items (keeping a snapshot
/// first), and, when the peer is [SyncPeer.writable], sends it the
/// changed PDFs and the merged library. [sendPdfs] off sends no PDFs.
Future<SyncReport> runSync(
  SyncPeer peer, {
  bool sendPdfs = true,
  String? note,
}) async {
  final lib = Library.shared;
  final (state, local) = await prepareLocal();
  final remote = await peer.readManifest();
  final plan = mergeLibraries(
    local,
    remote ?? SyncManifest(),
    sendPdfs: sendPdfs && peer.writable,
  );

  // Fetch every PDF first, so a failed download changes nothing.
  final incoming = <String, String>{};
  for (final uid in plan.downloadPdfs) {
    final bytes = await peer.readPdf(uid);
    if (AppStorage.persistent) {
      final rel = 'sync-incoming/$uid.pdf';
      final f = AppStorage.file(rel);
      await f.parent.create(recursive: true);
      await f.writeAsBytes(bytes, flush: true);
      incoming[uid] = rel;
    } else {
      incoming[uid] = '';
    }
  }

  var received = 0;
  if (plan.localChanged) {
    await Backups.snapshot('Before sync');
    received = applyPlan(
      plan,
      lib,
      pdfFile: (item, id) {
        final tmp = incoming[item.uid];
        if (tmp == null) return null;
        if (tmp.isEmpty) return 'scores/$id.pdf';
        final rel = 'scores/$id.pdf';
        final target = AppStorage.file(rel);
        if (target.existsSync()) {
          target.deleteSync();
        } else {
          target.parent.createSync(recursive: true);
        }
        AppStorage.file(tmp).renameSync(target.path);
        state.recordPdf(rel, item.pdf!);
        return rel;
      },
      marks: (id, m) => m.isEmpty
          ? AppStorage.remove('marks/$id')
          : AppStorage.write('marks/$id', m),
    );
    ScoreMarks.clearCache();
  }

  var sent = 0;
  if (peer.writable &&
      (plan.remoteChanged || remote == null || peer.mustWrite)) {
    for (final uid in plan.uploadPdfs) {
      final s = lib.scoreByUid(uid);
      if (s != null) await peer.writePdf(uid, await scorePdfBytes(s));
    }
    await peer.writeManifest(plan.merged);
    sent = _countChanged(plan.merged, remote);
  }

  if (AppStorage.root case final root?) {
    final dir = Directory('${root.path}/sync-incoming');
    if (dir.existsSync()) dir.deleteSync(recursive: true);
  }
  state
    ..remember(localManifest(lib, state))
    ..save();
  await AppStorage.flush();
  return SyncReport(received: received, sent: sent, note: note);
}

/// This library's manifest, ready to merge: saved, and with edits the
/// library didn't stamp (marks…) counted as made now.
Future<(SyncState, SyncManifest)> prepareLocal() async {
  await AppStorage.flush();
  final lib = Library.shared;
  final state = SyncState.load();
  final local = localManifest(lib, state);
  final edits = untrackedEdits({
    ...local.scores,
    ...local.setlists,
  }, state.base);
  if (edits.isEmpty) return (state, local);
  lib
    ..markEdited(edits, DateTime.now().toUtc())
    ..syncApplied();
  return (state, localManifest(lib, state));
}

/// This library's manifest, with marks and PDF fingerprints.
SyncManifest localManifest(Library lib, SyncState state) => manifestOf(
  lib,
  marks: (id) => AppStorage.read('marks/$id') ?? const {},
  pdf: state.pdfOf,
);

int _countChanged(SyncManifest merged, SyncManifest? before) {
  var n = 0;
  for (final (now, old) in [
    (merged.scores, before?.scores),
    (merged.setlists, before?.setlists),
  ]) {
    for (final e in now.entries) {
      if (old?[e.key]?.contentKey != e.value.contentKey) n++;
    }
  }
  return n;
}
