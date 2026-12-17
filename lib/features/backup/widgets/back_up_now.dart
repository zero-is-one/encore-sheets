import 'dart:async';

import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../backup_nav.dart';
import '../places/backup_places.dart';
import '../places/backup_texts.dart';
import 'backup_hero.dart';
import 'backup_rows.dart';
import 'library_status.dart';

/// "Back up now": brings the manual places [ids] up to date.
class BackUpNowButton extends StatelessWidget {
  const BackUpNowButton({
    required this.nav,
    required this.ids,
    this.soft = false,
    super.key,
  });

  final BackupNav nav;
  final List<String> ids;

  /// Not the main thing to do here.
  final bool soft;

  Future<void> _save(AppLocalizations l10n) async {
    final backup = BackupPlaces.shared;
    final made = await Future.wait([for (final id in ids) backup.resume(id)]);
    // A place that couldn't be reached says so itself.
    final silent = [
      for (final (i, id) in ids.indexed)
        if (!made[i] && backup.byId(id)?.problem == null) id,
    ];
    if (silent.isNotEmpty) nav.toast(l10n.backupNowFailed);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final busy = ids.contains(BackupPlaces.shared.running);
    final onTap = busy ? null : () => unawaited(_save(l10n));
    return soft
        ? softButton(l10n.backupNow, onTap)
        : amberButton(l10n.backupNow, onTap);
  }
}

/// A manual place being brought up to date; [named] says which.
class BackingUpHero extends StatelessWidget {
  const BackingUpHero({required this.place, this.named = false, super.key});

  final BackupPlace place;
  final bool named;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return BackupHero(
      icon: TablerIcons.cloud_upload,
      color: EncoreColors.amber,
      title: named
          ? l10n.backupFirstTo(placeName(l10n, place))
          : l10n.backupNowRunning,
      body: l10n.backupPlaceFirstBody,
      progress: FirstBackupProgress(place: place.id),
    );
  }
}
