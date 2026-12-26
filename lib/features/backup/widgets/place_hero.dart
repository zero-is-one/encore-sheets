import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/models/relative_time.dart';
import '../../../core/theme/encore_colors.dart';
import '../../import/cloud/cloud_connect.dart';
import '../backup_nav.dart';
import '../places/backup_places.dart';
import '../places/backup_texts.dart';
import 'back_up_now.dart';
import 'backup_hero.dart';
import 'backup_rows.dart';
import 'library_status.dart';

/// How a place stands, and what can be done about it.
class PlaceHero extends StatelessWidget {
  const PlaceHero({required this.nav, required this.place, super.key});

  final BackupNav nav;
  final BackupPlace place;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final backup = BackupPlaces.shared;
    final id = place.id;
    if (BackupPlaces.libraryEmpty) {
      return BackupHero(
        icon: TablerIcons.clock,
        color: EncoreColors.textTertiary,
        title: l10n.cloudBackupEmpty,
        body: l10n.cloudBackupEmptyBody,
      );
    }
    final state = BackupPlaces.stateOf(place);
    if (place.manual &&
        backup.running == id &&
        (state == PlaceState.ok || state == PlaceState.manual)) {
      return BackingUpHero(place: place);
    }
    return switch (state) {
      PlaceState.manual => BackupHero(
        icon: TablerIcons.clock,
        color: EncoreColors.textTertiary,
        title: placeLast(l10n, place),
        body: place.problem != null
            ? placeProblem(l10n, place)
            : place.last == null
            ? l10n.backupManuallyNote
            : l10n.backupManualSince,
        actions: [
          if (place.problem == PlaceProblem.needsWifi && !place.cellular)
            softButton(
              l10n.backupCellularNow,
              () => unawaited(backup.resume(id, cellular: true)),
            ),
          BackUpNowButton(nav: nav, ids: [id]),
        ],
      ),
      PlaceState.ok => BackupHero(
        icon: TablerIcons.check,
        color: EncoreColors.emerald,
        title: l10n.backupPlaceOk,
        body: [
          l10n.backupPlaceLast(relativeTime(l10n, place.last)),
          if (place.kind == PlaceKind.device) ...[
            l10n.backupPlaceDeviceNote,
            if (defaultTargetPlatform == TargetPlatform.android)
              l10n.backupUninstallNote,
          ],
          if (place.skipped > 0) l10n.cloudSidebarSkipped(place.skipped),
        ].join('\n'),
        actions: [
          if (place.manual)
            BackUpNowButton(nav: nav, ids: [id])
          else
            KeepCopyButton(nav: nav, id: id),
        ],
      ),
      PlaceState.first => BackupHero(
        icon: TablerIcons.cloud_upload,
        color: EncoreColors.waiting,
        title: l10n.backupPlaceFirst,
        body: l10n.backupPlaceFirstBody,
        progress: FirstBackupProgress(place: id),
        actions: [softButton(l10n.cloudBackupPause, () => backup.pause(id))],
      ),
      PlaceState.paused => BackupHero(
        icon: TablerIcons.player_pause,
        color: EncoreColors.waiting,
        title: l10n.cloudBackupPaused,
        body: l10n.cloudBackupPausedBody,
        actions: [
          amberButton(
            l10n.cloudBackupResume,
            () => unawaited(backup.resume(id)),
          ),
        ],
      ),
      PlaceState.wifi => BackupHero(
        icon: TablerIcons.clock,
        color: EncoreColors.waiting,
        title: l10n.backupWaitingWifi,
        body: l10n.backupPlaceWifiBody,
        actions: [
          amberButton(
            l10n.backupCellularNow,
            () => unawaited(backup.resume(id, cellular: true)),
          ),
        ],
      ),
      PlaceState.offline => BackupHero(
        icon: TablerIcons.clock,
        color: EncoreColors.waiting,
        title: placeAway(l10n, place),
        body: place.kind == PlaceKind.folder
            ? l10n.backupPlaceUnpluggedBody
            : l10n.backupPlaceOfflineBody,
        actions: [_retry(l10n)],
      ),
      PlaceState.failing => BackupHero(
        icon: TablerIcons.alert_circle,
        color: EncoreColors.rose,
        title: placeFailing(l10n, place),
        body: [
          placeProblem(l10n, place),
          if (backup.places.any(
            (p) =>
                p.id != id &&
                p.away &&
                BackupPlaces.stateOf(p) == PlaceState.ok,
          ))
            l10n.backupOthersFine,
        ].join(' '),
        actions: [
          if (BackupPlaces.accountOf(place.where)?.signedOut ?? false)
            amberButton(
              l10n.cloudBackupSignIn,
              () => unawaited(_signIn(context)),
            )
          else
            _retry(l10n),
        ],
      ),
    };
  }

  Future<void> _signIn(BuildContext context) async {
    final account = BackupPlaces.accountOf(place.where);
    if (account == null) return;
    final again = await reconnectCloud(context, account);
    if (again == null) return;
    await BackupPlaces.shared.resume(place.id);
    unawaited(nav.finder.look());
  }

  Widget _retry(AppLocalizations l10n) => amberButton(
    l10n.commonRetry,
    BackupPlaces.shared.running == place.id
        ? null
        : () => unawaited(BackupPlaces.shared.resume(place.id)),
  );
}
