import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../../import/cloud/cloud_accounts.dart';
import '../backup_card.dart';
import '../places/backup_places.dart';
import '../places/backup_texts.dart';
import '../places/library_restore.dart';

/// How backups stand, in one line at the bottom of the Tools menu. Tapping
/// it opens Backup, at the place with a problem if there's one.
class BackupSidebarStatus extends StatelessWidget {
  const BackupSidebarStatus({this.onTap, super.key});

  /// Opens Backup.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([
      BackupPlaces.shared,
      LibraryRestore.shared,
      CloudAccounts.shared,
    ]),
    builder: (context, _) => Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: _line(context.l10n),
    ),
  );

  Widget _line(AppLocalizations l10n) {
    final restore = LibraryRestore.shared;
    if (restore.active) {
      return SidebarStatusRow(
        icon: TablerIcons.cloud_download,
        color: EncoreColors.amber,
        text: l10n.cloudSidebarRestoring((restore.progress * 100).floor()),
        onTap: onTap,
      );
    }
    final backup = BackupPlaces.shared;
    final places = backup.places;
    if (BackupPlaces.libraryEmpty) {
      return SidebarStatusRow(
        icon: TablerIcons.clock,
        color: EncoreColors.textTertiary,
        text: l10n.cloudBackupEmpty,
        onTap: onTap,
      );
    }
    if (places.isEmpty) {
      return SidebarStatusRow(
        icon: TablerIcons.alert_circle,
        color: EncoreColors.rose,
        text: l10n.backupSidebarNone,
        detail: l10n.cloudSidebarFix,
        alert: true,
        onTap: onTap,
      );
    }
    BackupPlace? where(bool Function(BackupPlace p, PlaceState s) f) =>
        places.where((p) => f(p, BackupPlaces.stateOf(p))).firstOrNull;

    if (where((_, s) => s == PlaceState.failing) case final p?) {
      return _failing(l10n, p);
    }
    if (where((p, s) => s == PlaceState.first && p.id == backup.running)
        case final p?) {
      return SidebarStatusRow(
        icon: TablerIcons.cloud_upload,
        color: EncoreColors.amber,
        text: l10n.backupSidebarFirst(
          placeName(l10n, p),
          ((backup.progress ?? 0) * 100).floor(),
        ),
        lines: 2,
        onTap: onTap,
      );
    }
    final fine = [
      for (final p in places)
        if (BackupPlaces.stateOf(p) == PlaceState.ok) p,
    ];
    if (!fine.any((p) => p.away)) {
      if (where((p, s) => p.away && s != PlaceState.ok) case final p?) {
        final paused = BackupPlaces.stateOf(p) == PlaceState.paused;
        return SidebarStatusRow(
          icon: paused ? TablerIcons.player_pause : TablerIcons.clock,
          color: EncoreColors.amber,
          text: paused
              ? l10n.cloudBackupPaused
              : BackupPlaces.stateOf(p) == PlaceState.wifi
              ? l10n.backupWaitingWifi
              : l10n.backupWaiting,
          lines: 2,
          onTap: onTap,
        );
      }
      return SidebarStatusRow(
        icon: fine.isEmpty ? TablerIcons.clock : TablerIcons.device_tablet,
        color: EncoreColors.amber,
        text: fine.isEmpty
            ? l10n.coreSidebarNoBackupYet
            : l10n.backupSidebarHere,
        lines: 2,
        onTap: onTap,
      );
    }
    final skipped = fine.fold(0, (n, p) => p.skipped > n ? p.skipped : n);
    return SidebarStatusRow(
      icon: skipped > 0 ? TablerIcons.alert_circle : TablerIcons.circle_check,
      color: skipped > 0 ? EncoreColors.amber : EncoreColors.emerald,
      text: l10n.backupSidebarPlaces(fine.length),
      detail: skipped > 0 ? l10n.cloudSidebarSkipped(skipped) : null,
      onTap: onTap,
    );
  }

  Widget _failing(AppLocalizations l10n, BackupPlace p) {
    final name = placeName(l10n, p);
    final account = BackupPlaces.accountOf(p.where);
    return SidebarStatusRow(
      icon: TablerIcons.alert_circle,
      color: EncoreColors.rose,
      text: account?.signedOut ?? false
          ? l10n.backupSidebarSignedOut(name)
          : p.problem == PlaceProblem.full
          ? l10n.backupSidebarFull(name)
          : l10n.backupSidebarFailed(name),
      detail: l10n.backupSidebarDays(p.daysWithout),
      lines: 2,
      alert: true,
      onTap: onTap == null
          ? null
          : () {
              BackupCard.showPlace(p.id);
              onTap!();
            },
    );
  }
}

/// One line on how backups stand in the Tools menu: an icon, the words,
/// a second line if there's more to say; red when it's an [alert].
class SidebarStatusRow extends StatelessWidget {
  const SidebarStatusRow({
    required this.icon,
    required this.color,
    required this.text,
    this.detail,
    this.lines = 1,
    this.alert = false,
    this.opens = true,
    this.onTap,
    super.key,
  });

  final IconData icon;

  /// The icon's color.
  final Color color;
  final String text;
  final String? detail;

  /// The most lines [text] takes.
  final int lines;
  final bool alert;

  /// Shows a chevron: tapping opens more.
  final bool opens;
  final VoidCallback? onTap;

  static const _alertText = Color(0xFFFDA4B2);

  @override
  Widget build(BuildContext context) {
    final fg = alert ? _alertText : EncoreColors.textPrimary;
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 44),
      child: Tap(
        onTap: onTap,
        color: alert
            ? EncoreColors.rose.withValues(alpha: 0.1)
            : EncoreColors.fillFaint,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Row(
            children: [
              SizedBox(
                width: 16,
                child: Center(child: AppIcon(icon, size: 14, color: color)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      text,
                      maxLines: lines,
                      overflow: TextOverflow.ellipsis,
                      style: EncoreText.sans(size: TextSize.callout, color: fg),
                    ),
                    if (detail case final d?)
                      Text(
                        d,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: EncoreText.sans(
                          size: TextSize.footnote,
                          color: fg,
                        ),
                      ),
                  ],
                ),
              ),
              if (opens)
                AppIcon(
                  TablerIcons.chevron_right,
                  size: 12,
                  color: alert ? _alertText : EncoreColors.textMuted,
                  directional: true,
                ),
            ],
          ),
        ),
      ),
    );
  }
}
