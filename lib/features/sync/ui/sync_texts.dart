import '../../../core/known_problem.dart';
import '../../../core/l10n/l10n.dart';
import '../../../core/models/score_section.dart';
import '../backup/backup_peer.dart';
import '../cloud/cloud_peer.dart';
import '../cloud/sync_drive.dart';
import '../device/connection.dart';
import '../model/sync_event.dart';
import '../model/sync_options.dart';
import '../model/sync_plan.dart';
import '../run/sync_peer.dart';
import '../run/sync_session.dart';

/// The words of the sync screen, in the user's language.
extension SyncTexts on AppLocalizations {
  String laneName(Lane lane) => switch (lane) {
    Lane.newScores => syncLaneNew,
    Lane.details => syncLaneDetails,
    Lane.annotations => syncLaneAnnotations,
    Lane.midi => syncLaneMidi,
    Lane.audio => syncLaneAudio,
    Lane.groups => syncLaneGroups,
    Lane.trash => syncLaneTrash,
  };

  String sectionName(ScoreSection s) => switch (s) {
    ScoreSection.document => syncPartDocument,
    ScoreSection.details => syncLaneDetails,
    ScoreSection.groups => syncPartLibraries,
    ScoreSection.display => syncLaneDisplay,
    ScoreSection.midi => syncLaneMidi,
    ScoreSection.annotations => syncLaneAnnotations,
    ScoreSection.audio => syncLaneAudio,
  };

  /// "this device" or the other side's name.
  String sideName(SyncSide side, String other) =>
      side == SyncSide.here ? syncThisDevice : other;

  String ruleName(MergeRule r, SyncMode mode) => switch (r) {
    MergeRule.newest => syncRuleNewest,
    MergeRule.ask => syncRuleAsk,
    MergeRule.onlyNew => syncRuleOnlyNew,
    MergeRule.onlyNewAsk => syncRuleOnlyNewAsk,
    MergeRule.alwaysThis => syncRuleAlwaysThis,
    MergeRule.alwaysOther => switch (mode) {
      SyncMode.device => syncRuleAlwaysOtherDevice,
      SyncMode.cloud => syncRuleAlwaysFolder,
      SyncMode.backup => syncRuleAlwaysBackup,
    },
  };

  String directionName(SyncDirection d, SyncMode mode) => switch (d) {
    SyncDirection.toThis => syncDirToThis,
    SyncDirection.twoWay => syncDirTwoWay,
    SyncDirection.toOther =>
      mode == SyncMode.cloud ? syncDirToFolder : syncDirToOther,
  };

  String audioModeName(AudioMode m) => switch (m) {
    AudioMode.ignore => syncAudioIgnore,
    AudioMode.noTransfer => syncAudioNoTransfer,
    AudioMode.transfer => syncAudioTransfer,
  };

  /// A status-log line; [other] is the other side's name.
  String eventText(SyncEvent e, String other) {
    final side = e.side == null ? '' : sideName(e.side!, other);
    return switch (e.kind) {
      SyncEventKind.started => syncLogStarted(e.name),
      SyncEventKind.reading => syncLogReading(side),
      SyncEventKind.comparing => syncLogComparing(e.name),
      SyncEventKind.adding => syncLogAdding(e.name, side),
      SyncEventKind.updating => syncLogUpdating(
        laneName(e.lane ?? Lane.details).toLowerCase(),
        e.name,
        side,
      ),
      SyncEventKind.trashing => syncLogTrashing(e.name, side),
      SyncEventKind.addingGroup => syncLogAddingGroup(e.name, side),
      SyncEventKind.updatingGroup => syncLogUpdatingGroup(e.name, side),
      SyncEventKind.deletingGroup => syncLogDeletingGroup(e.name, side),
      SyncEventKind.keptParent => syncLogKeptParent(e.name),
      SyncEventKind.matched => syncLogMatched(e.name),
      SyncEventKind.noPdf => syncLogNoPdf(e.name),
      SyncEventKind.receiving => syncLogReceiving(e.index, e.count),
      SyncEventKind.sending => syncLogSending(e.index, e.count, e.name),
      SyncEventKind.retrying => syncLogRetrying,
      SyncEventKind.applying => syncLogApplying(side),
      SyncEventKind.imported => syncLogImported(e.name),
      SyncEventKind.skipped => syncLogSkipped(e.name),
      SyncEventKind.keptInk => syncLogKeptInk(e.count),
      SyncEventKind.heldBook => syncLogHeldBook(e.name, side, e.pieces),
      SyncEventKind.finished => syncLogFinished,
      SyncEventKind.failed => syncLogFailed(e.name),
      SyncEventKind.cancelled => syncLogCancelled,
    };
  }

  String warningText(SyncWarning w, String other) => switch (w.kind) {
    SyncWarningKind.emptySource =>
      (w.trash ? syncWarnEmpty : syncWarnEmptyNoTrash)(
        sideName(w.side ?? SyncSide.here, other),
      ),
    SyncWarningKind.massDelete =>
      (w.trash ? syncWarnMassDelete : syncWarnMassDeleteNoTrash)(
        w.count,
        sideName(w.side ?? SyncSide.here, other),
      ),
    SyncWarningKind.replacedInk => syncWarnReplacedInk(
      w.count,
      sideName(w.side ?? SyncSide.here, other),
    ),
    SyncWarningKind.clockSkew => syncWarnClock(
      (w.offset?.inMinutes.abs() ?? 0),
      other,
    ),
    SyncWarningKind.newFolder => syncWarnNewFolder,
  };

  /// What went wrong, for a message.
  String syncError(Object e) => switch (e) {
    DeviceError(:final problem, :final detail) => switch (problem) {
      DeviceProblem.lost => syncErrLost,
      DeviceProblem.refused => syncErrRefused,
      DeviceProblem.busy => syncErrBusy,
      DeviceProblem.version => syncErrVersion,
      DeviceProblem.unreachable => syncErrUnreachable,
      DeviceProblem.failed => syncErrOther(detail),
      DeviceProblem.ended => syncErrOtherDevice,
    },
    DriveError(:final problem, :final status) => switch (problem) {
      DriveProblem.auth => syncErrAuth,
      DriveProblem.full => syncErrFull,
      DriveProblem.missingFolder => syncErrFolderMissing,
      DriveProblem.cantMakeFolder => syncErrMakeFolder,
      DriveProblem.unreachable => syncErrUnreachable,
      DriveProblem.status => syncErrStatus('${status ?? ''}'),
    },
    FolderError(:final problem) => switch (problem) {
      FolderProblem.notSyncFolder => syncErrNotSyncFolder,
      FolderProblem.newerVersion => syncErrVersion,
    },
    BackupError(:final problem) => switch (problem) {
      BackupProblem.notBackup => syncErrNotBackup,
      BackupProblem.noScores => syncErrBackupEmpty,
      BackupProblem.damaged => errorBadFormat,
    },
    BackupTooNew() => cloudRestoreTooNew,
    SyncConflict() => syncErrConflict,
    SyncCancelled() => syncLogCancelled,
    _ => syncErrOther(
      '$e'
          .replaceFirst(RegExp(r'^\w*(Exception|Error): '), '')
          .replaceFirst(RegExp(r', errno = .*$'), ''),
    ),
  };
}
