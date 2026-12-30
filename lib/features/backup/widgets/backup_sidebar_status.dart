import 'dart:async';

import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/models/relative_time.dart';
import '../../../core/theme/encore_colors.dart';
import '../../import/cloud/cloud_accounts.dart';
import '../../import/cloud/cloud_connect.dart';
import '../../import/cloud/cloud_service.dart';
import '../backup_card.dart';
import '../places/backup_places.dart';
import '../places/backup_texts.dart';
import '../places/library_restore.dart';
import 'backup_menu_parts.dart';

/// How backups stand, at the bottom of the Tools menu. One small line
/// while everything goes by itself, also when changes wait for Wi-Fi or a
/// drive; a card with the button that helps when the user has to act.
class BackupSidebarStatus extends StatelessWidget {
  const BackupSidebarStatus({
    this.onTap,
    this.locked = false,
    this.oneLine = false,
    super.key,
  });

  /// Opens Backup.
  final VoidCallback? onTap;

  /// Restrictions lock Backup: the buttons go through [onTap] too, which
  /// says so.
  final bool locked;

  /// The card is one line too, where there's little height.
  final bool oneLine;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([
      BackupPlaces.shared,
      LibraryRestore.shared,
      CloudAccounts.shared,
    ]),
    builder: (context, _) => _status(context, context.l10n),
  );

  Widget _status(BuildContext context, AppLocalizations l10n) {
    final restore = LibraryRestore.shared;
    if (restore.incomplete) {
      return _line(TablerIcons.alert_triangle, l10n.cloudRestoreIncomplete);
    }
    if (restore.active) {
      return _line(
        TablerIcons.cloud_download,
        l10n.cloudSidebarRestoring((restore.progress * 100).floor()),
      );
    }
    if (BackupPlaces.libraryEmpty) {
      return _line(
        TablerIcons.clock,
        l10n.cloudBackupEmpty,
        color: EncoreColors.textTertiary,
      );
    }
    final backup = BackupPlaces.shared;
    final places = backup.places;
    if (places.isEmpty) {
      return BackupMenuCard(
        oneLine: oneLine,
        title: l10n.backupSidebarNone,
        detail: l10n.backupMenuHereNote,
        alert: true,
        onTap: onTap,
        action: l10n.backupMenuAddRemote,
        onAction: _add,
      );
    }
    BackupPlace? where(bool Function(BackupPlace p, PlaceState s) f) =>
        places.where((p) => f(p, BackupPlaces.stateOf(p))).firstOrNull;

    final fine = [
      for (final p in places)
        if (p.away && BackupPlaces.stateOf(p) == PlaceState.ok) p,
    ];
    // What's wrong away from this device comes first.
    final failing =
        where((p, s) => p.away && s == PlaceState.failing) ??
        where((_, s) => s == PlaceState.failing);
    if (failing != null) {
      return _failing(context, l10n, failing, fine.firstOrNull);
    }
    if (where((p, s) => s == PlaceState.first && p.id == backup.running)
        case final p?) {
      return _line(
        TablerIcons.cloud_upload,
        l10n.backupMenuFirst(((backup.progress ?? 0) * 100).floor()),
        at: p,
      );
    }
    if (fine.isNotEmpty) return _fine(l10n, fine);
    if (where((p, _) => p.away) case final p?) return _waiting(l10n, p);
    return BackupMenuCard(
      oneLine: oneLine,
      icon: TablerIcons.device_tablet,
      title: l10n.backupMenuHere,
      detail: l10n.backupMenuHereNote,
      onTap: onTap,
      action: l10n.backupMenuAddRemote,
      onAction: _add,
    );
  }

  /// The places [fine], away from this device, are as they should be.
  Widget _fine(AppLocalizations l10n, List<BackupPlace> fine) {
    if (fine.any((p) => p.id == BackupPlaces.shared.running)) {
      return _line(TablerIcons.cloud_upload, l10n.backupMenuSaving);
    }
    final most = fine.reduce((a, b) => b.skipped > a.skipped ? b : a);
    if (most.skipped > 0) {
      return _line(
        TablerIcons.alert_triangle,
        l10n.backupMenuSkipped(most.skipped),
        color: EncoreColors.attention,
        at: most,
      );
    }
    final latest = fine.reduce((a, b) => b.last!.isAfter(a.last!) ? b : a);
    // An old time would look like a problem when nothing changed since.
    final old =
        !latest.changed &&
        DateTime.now().difference(latest.last!) > const Duration(days: 1);
    return _line(
      TablerIcons.circle_check,
      old
          ? l10n.backupMenuAllSaved
          : l10n.backupMenuSaved(relativeTime(l10n, latest.last)),
      color: EncoreColors.emerald,
    );
  }

  /// No place away from this device is up to date, but [p] will be by
  /// itself, or once the user goes on with it.
  Widget _waiting(AppLocalizations l10n, BackupPlace p) {
    if (p.manual && p.id == BackupPlaces.shared.running) {
      return _line(TablerIcons.cloud_upload, l10n.backupMenuSaving, at: p);
    }
    final until = placeUntil(l10n, p);
    return switch (BackupPlaces.stateOf(p)) {
      PlaceState.paused => _line(
        TablerIcons.player_pause,
        l10n.backupMenuFirstPaused,
        at: p,
      ),
      PlaceState.wifi => _line(
        TablerIcons.wifi,
        l10n.backupMenuWhy(until, l10n.backupMenuNoWifi),
        at: p,
      ),
      PlaceState.offline when p.kind == PlaceKind.folder => _line(
        TablerIcons.plug_connected_x,
        l10n.backupMenuWhy(until, l10n.backupMenuUnplugged),
        at: p,
      ),
      PlaceState.offline => _line(
        TablerIcons.cloud_off,
        l10n.backupMenuWhy(until, l10n.backupMenuOffline),
        at: p,
      ),
      // As the user chose: nothing to warn of.
      PlaceState.manual => _line(
        TablerIcons.clock,
        placeLast(l10n, p),
        color: EncoreColors.textTertiary,
        at: p,
      ),
      _ => _line(TablerIcons.clock, until, at: p),
    };
  }

  /// The place [p] needs the user; [fine] is one that's up to date.
  Widget _failing(
    BuildContext context,
    AppLocalizations l10n,
    BackupPlace p,
    BackupPlace? fine,
  ) {
    final name = placeName(l10n, p);
    final account = BackupPlaces.accountOf(p.where);
    final signedOut = account?.signedOut ?? false;
    final String problem;
    var action = l10n.backupMenuSeeHow;
    VoidCallback? onAction = _at(p);
    if (p.kind == PlaceKind.cloud && account == null) {
      problem = l10n.backupMenuGone;
    } else if (signedOut) {
      problem = l10n.backupSidebarSignedOut(name);
      // iCloud is signed in to in the device's settings.
      if (account!.service != CloudService.iCloudDrive) {
        action = l10n.cloudBackupSignIn;
        onAction = _or(() => unawaited(_signIn(context, p, account)));
      }
    } else if (p.problem == PlaceProblem.full) {
      problem = l10n.backupSidebarFull(name);
    } else {
      problem = p.problem?.passing ?? false
          ? l10n.backupMenuUnreachable(name)
          : l10n.backupMenuFailed(name);
      action = l10n.commonRetry;
      onAction = BackupPlaces.shared.running == p.id
          ? null
          : _or(() => unawaited(BackupPlaces.shared.resume(p.id)));
    }
    final days = p.daysWithout;
    return BackupMenuCard(
      oneLine: oneLine,
      title: fine == null
          ? problem
          : l10n.backupMenuSavedIn(placeName(l10n, fine)),
      detail: fine != null
          ? problem
          : days > 0
          ? l10n.cloudBackupFailedDays(days)
          : placeUntil(l10n, p),
      alert: fine == null,
      onTap: _at(p),
      action: action,
      onAction: onAction,
    );
  }

  Future<void> _signIn(
    BuildContext context,
    BackupPlace p,
    CloudAccount account,
  ) async {
    if (await reconnectCloud(context, account) == null) return;
    await BackupPlaces.shared.resume(p.id);
  }

  Widget _line(IconData icon, String text, {Color? color, BackupPlace? at}) =>
      BackupMenuLine(
        icon: icon,
        color: color ?? EncoreColors.waiting,
        text: text,
        onTap: at == null ? onTap : _at(at),
      );

  VoidCallback? _or(VoidCallback act) => locked ? onTap : act;

  /// Opens Backup at the place [p].
  VoidCallback? _at(BackupPlace p) =>
      _opening(() => BackupCard.showPlace(p.id));

  /// Opens Backup where a place is added.
  VoidCallback? get _add => _opening(BackupCard.showAddPlace);

  /// Opens Backup where [choose] says.
  VoidCallback? _opening(VoidCallback choose) => onTap == null || locked
      ? onTap
      : () {
          choose();
          onTap!();
        };
}
