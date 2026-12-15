import '../../../core/l10n/l10n.dart';
import '../../import/cloud/cloud_service.dart';
import '../../sync/cloud/sync_drive.dart';
import 'cloud_backup.dart';
import 'cloud_restore.dart';

/// What's wrong with backups to [service], and what helps.
String cloudProblemText(
  AppLocalizations l10n,
  CloudBackupProblem problem,
  CloudService service,
) {
  final name = service.label(l10n);
  return switch (problem) {
    CloudBackupProblem.signedOut =>
      service == CloudService.iCloudDrive
          ? l10n.cloudICloudOff
          : l10n.cloudBackupProblemSignedOut(name),
    CloudBackupProblem.full => l10n.cloudBackupProblemFull(name),
    CloudBackupProblem.offline => l10n.cloudBackupProblemOffline(name),
    CloudBackupProblem.needsWifi => l10n.cloudBackupProblemWifi,
    CloudBackupProblem.failed => l10n.cloudBackupProblemOther,
  };
}

/// "Not backed up for 9 days", or that the last one didn't finish when
/// it's been less than a day or none was ever made.
String cloudFailingTitle(AppLocalizations l10n, CloudBackup backup) {
  final last = backup.last;
  final days = last == null ? 0 : DateTime.now().difference(last).inDays;
  return days == 0 ? l10n.cloudBackupFailed : l10n.cloudBackupFailedDays(days);
}

/// Why finding or restoring a backup failed; null for a failure with no
/// words of its own here.
String? cloudRestoreErrorText(
  AppLocalizations l10n,
  Object error,
  CloudService service,
) => switch (error) {
  BackupTooNew() => l10n.cloudRestoreTooNew,
  BackupFileLost() => l10n.cloudRestoreLost,
  DriveError(problem: DriveProblem.auth) => cloudProblemText(
    l10n,
    CloudBackupProblem.signedOut,
    service,
  ),
  _ => null,
};
