import 'dart:io';

import '../../../core/library/library.dart';
import '../local/applier.dart';
import '../model/snapshot.dart';
import '../model/sync_event.dart';
import '../model/sync_plan.dart';

/// Reports a line for the status log.
typedef SyncLog = void Function(SyncEvent e);

/// Reports progress through a step: [done] of [total].
typedef SyncProgress = void Function(int done, int total);

/// The other side of a sync: another device, a cloud folder or a backup.
abstract class SyncPeer {
  /// Tells peers apart in the per-peer records (a device's id, a folder's
  /// service and path).
  String get id;

  /// What the screen calls it ("Studio iPad", "Dropbox · /Quartet").
  String get name;

  /// Can't be changed (a backup).
  bool get readOnly => false;

  /// Has no library yet (an empty cloud folder): known after [snapshot].
  bool get isNew => false;

  /// The library here when a sync that really runs (not a preview) began;
  /// null otherwise. Reading may do more then, such as importing files dropped
  /// into a cloud folder: into this library, never one that a restore put in
  /// its place meanwhile.
  Library? library;

  /// Whether a sync really runs.
  bool get running => library != null;

  /// Must be read again before it really syncs, even when the preview's
  /// reading is recent (a cloud folder that imports dropped-in files).
  bool get rereadForRun => false;

  /// What it says it has isn't what it has any more, as [snapshot] found
  /// (files replaced by hand in a cloud folder): [apply] puts that right,
  /// also with nothing else to change.
  bool get outdated => false;

  /// Deleted scores go to a Trash there (not in a cloud folder).
  bool get hasTrash => true;

  /// Holds the library as written rather than on a device of its own (a
  /// cloud folder): also a track's settings without a file for them.
  bool get isFolder => false;

  /// The other side's clock minus this one's, when it can be measured.
  Duration? get clockOffset => null;

  /// The other side's library.
  Future<Snapshot> snapshot(SyncLog log, SyncProgress progress);

  /// Writes the other side's file [ref] to [dest].
  Future<void> fetch(FileRef ref, File dest);

  /// Makes [plan]'s changes on the other side; [local] gives this
  /// device's files. A cloud folder another device changed meanwhile
  /// throws [SyncConflict].
  Future<void> apply(
    SidePlan plan,
    FileSource local,
    SyncLog log,
    SyncProgress progress,
  );

  /// Called once the sync is over (successfully or not).
  Future<void> close() async {}
}

/// Either side changed while this sync ran: read them again and merge
/// again.
class SyncConflict implements Exception {
  const SyncConflict({this.edited = false});

  /// It's a device that was edited, not a folder another device wrote.
  final bool edited;

  @override
  String toString() => 'SyncConflict';
}

/// The sync was cancelled.
class SyncCancelled implements Exception {
  const SyncCancelled();

  @override
  String toString() => 'SyncCancelled';
}
