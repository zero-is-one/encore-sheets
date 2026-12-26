import 'dart:async';
import 'dart:io';
import 'dart:isolate';

import '../../../core/library/library.dart';
import '../../../core/storage/app_storage.dart';
import '../../../core/storage/db/library_db.dart' show LibraryDb;
import '../../../core/storage/pending_files.dart';
import '../engine/records.dart';
import '../model/snapshot.dart';
import '../model/sync_plan.dart';
import '../run/sync_peer.dart' show SyncCancelled, SyncConflict;
import 'fingerprints.dart';
import 'library_snapshot.dart';
import 'score_sections.dart';
import 'section_stamper.dart';
import 'setlist_removals.dart';
import 'stamp_sync.dart';
import 'still_fits.dart';

/// This device's side of a sync: its library as a [Snapshot], and its
/// files by content (to send them, or to reuse one it already has).
///
/// Reading a large library (every score's marks and ink, fingerprinting
/// new files) takes a while, so it happens in a background isolate: the
/// screen stays responsive and shows progress. Without storage (tests) it
/// reads the library in memory, here.
class LocalSide {
  LocalSide({Fingerprints? fingerprints})
    : fingerprints = fingerprints ?? Fingerprints.load();

  Fingerprints fingerprints;

  /// Library files by hash ("scores/3.pdf"), filled by [snapshot].
  final Map<String, String> _paths = {};

  /// [AppStorage.edits] when [snapshot] began reading: any later and what
  /// it read may be out of date.
  int readAt = -1;

  /// The library [snapshot] read.
  Library? _library;

  /// Whether that's still the one here: not when a restore put another in
  /// its place.
  bool get isCurrent => identical(_library, Library.shared);

  /// Checks that [plan], made from what [snapshot] read, still fits: throws
  /// [SyncConflict] when what it changes here was edited since, and
  /// [SyncCancelled] when another library took this one's place.
  Future<void> check(SidePlan plan) async {
    if (!isCurrent) throw const SyncCancelled();
    final read = _read;
    if (read == null || readAt == AppStorage.edits) return;
    final over = PlannedOver(plan, read);
    if (!over.sameIn(await saved(only: over.scores))) {
      throw const SyncConflict(edited: true);
    }
  }

  /// What [snapshot] read.
  Snapshot? _read;

  /// Reads the library ([onScore] hears progress); once more if it changed
  /// meanwhile.
  Future<Snapshot> snapshot({
    void Function(int done, int total)? onScore,
  }) async {
    final read = await _snapshot(onScore);
    return _read = readAt == AppStorage.edits ? read : await _snapshot(onScore);
  }

  Future<Snapshot> _snapshot(void Function(int, int)? onScore) async {
    // Saving dates what was edited, a change in turn: until there's none.
    for (var i = 0; i < 5; i++) {
      readAt = AppStorage.edits;
      await AppStorage.flush();
      if (readAt == AppStorage.edits) break;
    }
    _library = Library.shared;
    _paths.clear();
    final root = AppStorage.root;
    if (root == null) return _readHere(onScore);
    final removals = SetlistRemovals.noted;
    final r = await _readInBackground(root.parent.path, onScore);
    _paths.addAll(r.paths);
    fingerprints = Fingerprints.fromJson(r.fingerprints);
    await fingerprints.save();
    await _saveRows(r.rows);
    if (isCurrent) SetlistRemovals.forget(removals);
    return r.snapshot;
  }

  static const _rowsDoc = 'sync_items', _rowsKey = 'items';

  /// The rows kept of a library ([RecordRows]).
  static RecordRows rowsOf(DocSource docs) => {
    for (final MapEntry(:key, :value)
        in ((docs.read(_rowsDoc)?[_rowsKey] as Map?) ?? const {}).entries)
      if (value is Map) '$key': value.cast(),
    ...SetlistRemovals.rowsOf(docs),
  };

  Future<void> _saveRows(RowChanges rows) async {
    if (rows.isEmpty || !isCurrent) return;
    // What older versions of the app went by.
    AppStorage.remove('sync_memory');
    // Each save has the rows of its own only.
    await AppStorage.flush();
    AppStorage.writeParts(
      _rowsDoc,
      whole: () => {_rowsKey: rows},
      part: (key) => rows[key],
      keys: rows.keys,
    );
    await AppStorage.flush();
  }

  /// Keeps the records [plan] has for this device, now that its changes
  /// were made here: for what's as planned.
  Future<void> land(SidePlan plan) async {
    final deletes = plan.ops.any((o) => o is TrashScore);
    final dates = plan.deleted;
    if (plan.records.isEmpty && !deletes && dates.isEmpty || !isCurrent) return;
    SectionStamper.quietlySync(() => Library.shared.redateDeleted(dates));
    await AppStorage.flush();
    final root = AppStorage.root;
    if (root == null) return;
    final r = await _readInBackground(
      root.parent.path,
      null,
      only: plan.touched,
      plan: plan,
    );
    await _saveRows(r.rows);
  }

  /// The library as it's saved now, with only the scores in [only] and the
  /// books they're from (null: all of them). Files found by [snapshot] stay
  /// known.
  Future<Snapshot> saved({Set<String>? only}) async {
    await AppStorage.flush();
    final root = AppStorage.root;
    if (root == null) return _readHere(null, only: only);
    final r = await _readInBackground(root.parent.path, null, only: only);
    return r.snapshot;
  }

  Future<Snapshot> _readHere(
    void Function(int, int)? onScore, {
    Set<String>? only,
  }) async {
    final reader = SectionReader(
      const StorageDocs(),
      (rel) async {
        final ref = await fingerprints.of(rel);
        if (ref != null) _paths.putIfAbsent(ref.hash, () => rel);
        return ref;
      },
      StampMapper(),
      pending: PendingFiles.shared.paths,
    );
    final snap = await snapshotOf(
      Library.shared,
      reader,
      onScore: onScore,
      only: only,
    );
    await fingerprints.save();
    // Nothing is kept without storage: all there is to go by is dates.
    dateSnapshot(snap, only: only);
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

/// What the background read hands back.
typedef _Read = ({
  Snapshot snapshot,
  RowChanges rows,
  Map<String, String> paths,
  Map<String, Object?> fingerprints,
});

Future<_Read> _readInBackground(
  String base,
  void Function(int done, int total)? onScore, {
  Set<String>? only,
  SidePlan? plan,
}) async {
  final port = ReceivePort();
  final done = Completer<_Read>();
  port.listen((m) {
    switch (m) {
      case ('progress', final int d, final int t):
        onScore?.call(d, t);
      case ('done', final _Read r):
        done.complete(r);
        port.close();
      case ('error', final String e):
        done.completeError(StateError(e));
        port.close();
      // An uncaught error in the isolate: [error, stack].
      case [final Object? e, ...]:
        if (!done.isCompleted) done.completeError(StateError('$e'));
        port.close();
    }
  });
  await Isolate.spawn(_readLibrary, (
    port.sendPort,
    base,
    only,
    // As it is before the files are looked for: one that comes meanwhile
    // is found.
    PendingFiles.shared.paths,
    plan,
  ), onError: port.sendPort);
  return done.future;
}

/// Runs in the background isolate: opens the library folder read-only and
/// builds its snapshot (of the scores given, or all of them), with the rows
/// of records that changed; after a plan was carried out, those it leaves
/// ([LocalSide.land]).
Future<void> _readLibrary(
  (SendPort, String, Set<String>?, Set<String>, SidePlan?) args,
) async {
  final (out, base, some, pending, plan) = args;
  try {
    AppStorage.readOnly = true;
    await AppStorage.init(dir: Directory(base));
    final lib = await Library.readFrom(AppStorage.file(LibraryDb.fileName));
    final prints = Fingerprints.load();
    final paths = <String, String>{};
    final reader = SectionReader(
      const StorageDocs(),
      (rel) async {
        final ref = await prints.of(rel);
        if (ref != null) paths.putIfAbsent(ref.hash, () => rel);
        return ref;
      },
      StampMapper(),
      pending: pending,
    );
    final only = some == null
        ? null
        : {
            ...some,
            // They show their pages.
            for (final s in lib.scores)
              if (s.isItem && some.contains(s.uid)) s.parent,
          };
    var last = DateTime(0);
    final snap = await snapshotOf(
      lib,
      reader,
      only: only,
      onScore: (d, t) {
        final now = DateTime.now();
        if (d == t || now.difference(last).inMilliseconds > 100) {
          last = now;
          out.send(('progress', d, t));
        }
      },
    );
    final rows = LocalSide.rowsOf(const StorageDocs());
    final changed = dateSnapshot(snap, rows: rows, only: only);
    out.send((
      'done',
      (
        snapshot: snap,
        rows: plan == null
            ? changed
            : landing(plan, snap, rows, dated: changed),
        paths: paths,
        fingerprints: prints.toJson(),
      ),
    ));
  } on Object catch (e) {
    out.send(('error', '$e'));
  } finally {
    AppStorage.closeDatabase();
  }
}
