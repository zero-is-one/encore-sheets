import 'sync_plan.dart';

/// What a status-log line says. The screen words each in the user's
/// language.
enum SyncEventKind {
  /// Started (with the other side's [SyncEvent.name]).
  started,

  /// Reading this library or the other side's.
  reading,

  /// Comparing a score (hidden with "Show only differences").
  comparing,

  /// A score is added on [SyncEvent.side].
  adding,

  /// A part of a score ([SyncEvent.lane]) is replaced on a side.
  updating,

  /// A score goes to the Trash on a side.
  trashing,

  /// A setlist or library is added, changed or deleted on a side.
  addingGroup,
  updatingGroup,
  deletingGroup,

  /// A score that items still use wasn't deleted.
  keptParent,

  /// Two scores with different ids were found to be the same piece.
  matched,

  /// A score or blank paper couldn't be added: its PDF is missing on the
  /// other side too (or it's a backup without PDFs).
  noPdf,

  /// Files moving: [SyncEvent.index] of [SyncEvent.count].
  receiving,
  sending,

  /// Another device changed the folder meanwhile: merging again.
  retrying,

  /// Applying the changes.
  applying,

  /// A file was found in the cloud folder and imported as a new score.
  imported,

  /// Something was skipped ([SyncEvent.name] says what).
  skipped,

  /// Both sides marked [SyncEvent.count] scores: the other version is on a
  /// hidden layer.
  keptInk,

  finished,
  failed,
  cancelled,
}

/// One line of the status log.
class SyncEvent {
  SyncEvent(
    this.kind, {
    this.name = '',
    this.uid = '',
    this.side,
    this.lane,
    this.index = 0,
    this.count = 0,
    DateTime? at,
  }) : at = at ?? DateTime.now();

  final SyncEventKind kind;
  final String name;

  /// The score, setlist or library it concerns ('' : none).
  final String uid;
  final SyncSide? side;
  final Lane? lane;
  final int index;
  final int count;
  final DateTime at;

  /// A change, shown with "Show only differences" on (not a progress or
  /// "comparing" line).
  bool get isDifference => switch (kind) {
    SyncEventKind.adding ||
    SyncEventKind.updating ||
    SyncEventKind.trashing ||
    SyncEventKind.addingGroup ||
    SyncEventKind.updatingGroup ||
    SyncEventKind.deletingGroup ||
    SyncEventKind.keptParent ||
    SyncEventKind.matched ||
    SyncEventKind.noPdf ||
    SyncEventKind.imported ||
    SyncEventKind.skipped ||
    SyncEventKind.keptInk ||
    SyncEventKind.finished ||
    SyncEventKind.failed ||
    SyncEventKind.retrying => true,
    _ => false,
  };
}
