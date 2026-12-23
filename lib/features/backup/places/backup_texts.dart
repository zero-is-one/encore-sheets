import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart' show IconData;

import '../../../core/known_problem.dart';
import '../../../core/l10n/l10n.dart';
import '../../../core/models/relative_time.dart';
import '../../../core/storage/backup_parts.dart';
import '../../import/cloud/cloud_service.dart';
import '../../sync/cloud/sync_drive.dart';
import '../backup_labels.dart';
import 'backup_folder.dart';
import 'backup_places.dart';
import 'checkpoints.dart';
import 'library_restore.dart';

/// What a place is called: its service, with the account's name when there
/// are several of the same service; a folder by its name.
String placeName(AppLocalizations l10n, BackupPlace place) {
  switch (place.kind) {
    case PlaceKind.device:
      return l10n.backupThisDevice;
    case PlaceKind.folder:
      return folderLabel(place.where.ref);
    case PlaceKind.cloud:
      final account = BackupPlaces.accountOf(place.where);
      if (account == null) return l10n.backupDisconnected;
      final name = account.service.label(l10n);
      final several =
          BackupPlaces.shared.places
              .map((p) => BackupPlaces.accountOf(p.where)?.service)
              .where((s) => s == account.service)
              .length >
          1;
      return several && account.name.isNotEmpty
          ? '$name · ${account.name}'
          : name;
  }
}

IconData placeIcon(BackupWhere where) => switch (where.kind) {
  PlaceKind.device => TablerIcons.device_tablet,
  PlaceKind.folder => TablerIcons.folder,
  PlaceKind.cloud =>
    BackupPlaces.accountOf(where)?.service.icon ?? TablerIcons.cloud,
};

/// How [place] stands, in a few words.
String placeStatus(AppLocalizations l10n, BackupPlace place) =>
    switch (BackupPlaces.stateOf(place)) {
      PlaceState.ok =>
        place.skipped > 0
            ? l10n.cloudSidebarSkipped(place.skipped)
            : l10n.backupPlaceOk,
      PlaceState.first => l10n.backupPlaceFirst,
      PlaceState.paused => l10n.cloudBackupPaused,
      PlaceState.wifi => l10n.backupWaitingWifi,
      PlaceState.offline => placeAway(l10n, place),
      PlaceState.manual => l10n.backupPlaceManual(placeLast(l10n, place)),
      PlaceState.failing => placeFailing(l10n, place),
    };

/// That [place] can't be reached just now.
String placeAway(AppLocalizations l10n, BackupPlace place) =>
    place.kind == PlaceKind.folder
    ? l10n.backupPlaceUnplugged
    : l10n.backupPlaceOffline;

/// How far the backup in [place] goes, or that there's none yet.
String placeUntil(AppLocalizations l10n, BackupPlace place) =>
    switch (place.last) {
      final t? => backupUntil(l10n, t),
      null => l10n.coreSidebarNoBackupYet,
    };

/// "Last backup: 3 days ago", or that there's none yet.
String placeLast(AppLocalizations l10n, BackupPlace place) =>
    switch (place.last) {
      final t? => l10n.backupLastBackup(relativeTime(l10n, t)),
      null => l10n.coreSidebarNoBackupYet,
    };

/// "Not backed up here for 9 days", or that the last save didn't finish
/// when it's been less than a day.
String placeFailing(AppLocalizations l10n, BackupPlace place) {
  final days = place.daysWithout;
  return days == 0 ? l10n.backupPlaceFailed : l10n.backupPlaceFailedDays(days);
}

/// What's wrong with [place], and what helps.
String placeProblem(AppLocalizations l10n, BackupPlace place) {
  final account = BackupPlaces.accountOf(place.where);
  if (place.kind == PlaceKind.cloud && account == null) {
    return l10n.backupPlaceGone;
  }
  final name = placeName(l10n, place);
  final problem = account?.signedOut ?? false
      ? PlaceProblem.signedOut
      : place.problem;
  return switch (problem) {
    PlaceProblem.signedOut =>
      account?.service == CloudService.iCloudDrive
          ? l10n.cloudICloudOff
          : l10n.cloudBackupProblemSignedOut(name),
    PlaceProblem.full => switch (place.kind) {
      PlaceKind.cloud => l10n.cloudBackupProblemFull(name),
      PlaceKind.device => l10n.backupPlaceDeviceFull,
      PlaceKind.folder => l10n.backupPlaceFolderFull,
    },
    PlaceProblem.needsWifi =>
      place.manual ? l10n.backupManualWifi : l10n.cloudBackupProblemWifi,
    PlaceProblem.offline =>
      !place.manual
          ? l10n.cloudBackupProblemOffline(name)
          : place.kind == PlaceKind.folder
          ? l10n.backupManualUnplugged
          : l10n.backupManualOffline(name),
    PlaceProblem.damaged => l10n.backupPlaceDamaged,
    PlaceProblem.failed || null =>
      place.manual ? l10n.backupManualFailed : l10n.cloudBackupProblemOther,
  };
}

/// The parts of a library left out, in words; empty when nothing is.
String leftOut(
  AppLocalizations l10n, {
  required bool audio,
  required bool settings,
  required bool bindings,
}) => [
  if (!audio) l10n.backupPartRecordings,
  if (!settings) l10n.backupPartSettings,
  if (!bindings) l10n.backupPartBindings,
].join(', ');

/// What [place] holds: "Everything", "All but recordings".
String placeHolds(AppLocalizations l10n, BackupPlace place) {
  final out = leftOut(
    l10n,
    audio: place.audio,
    settings: place.settings,
    bindings: place.bindings,
  );
  return out.isEmpty ? l10n.backupEverything : l10n.backupAllBut(out);
}

/// What [copy] lacks; empty when nothing.
String copyLacks(AppLocalizations l10n, BackupCopy copy) {
  final out = leftOut(
    l10n,
    audio: copy.audio,
    settings: copy.parts.contains(BackupPart.settings),
    bindings: copy.parts.contains(BackupPart.bindings),
  );
  return out.isEmpty ? '' : l10n.backupWithout(out);
}

/// "5 older copies, every week", "Latest copy only", or "Manual, 5 older
/// copies".
String placeSchedule(AppLocalizations l10n, BackupPlace place) => place.manual
    ? (place.older
          ? l10n.backupScheduleManual(place.keep)
          : l10n.backupScheduleManualLatest)
    : place.older
    ? l10n.backupScheduleOlder(place.keep, place.every.name)
    : l10n.backupScheduleLatest;

/// "You can go back 5 weeks."
String placeReach(AppLocalizations l10n, BackupPlace place) {
  if (place.manual) return l10n.backupReachManual(place.keep);
  final count = place.every.reach(place.keep);
  return switch (place.every) {
    CheckpointEvery.day => l10n.backupReachDays(count),
    CheckpointEvery.week ||
    CheckpointEvery.twoWeeks => l10n.backupReachWeeks(count),
    CheckpointEvery.month => l10n.backupReachMonths(count),
  };
}

/// Why finding or restoring a backup failed; null for a failure with no
/// words of its own here.
String? restoreErrorText(
  AppLocalizations l10n,
  Object error,
  BackupWhere? where,
) => switch (error) {
  BackupTooNew() => l10n.cloudRestoreTooNew,
  BackupFileLost() => l10n.cloudRestoreLost,
  DriveError(problem: DriveProblem.auth) when where != null =>
    switch (BackupPlaces.accountOf(where)?.service) {
      CloudService.iCloudDrive => l10n.cloudICloudOff,
      final service? => l10n.cloudBackupProblemSignedOut(service.label(l10n)),
      null => l10n.backupPlaceGone,
    },
  DriveError(problem: DriveProblem.unreachable)
      when where?.kind == PlaceKind.folder =>
    l10n.backupPlaceUnplugged,
  _ => null,
};
