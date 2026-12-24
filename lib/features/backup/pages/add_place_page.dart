import 'dart:async';

import 'package:file_selector/file_selector.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../reader/settings/settings_rows.dart';
import '../backup_nav.dart';
import '../places/backup_places.dart';
import '../places/backup_texts.dart';
import '../places/place_drives.dart';
import '../widgets/backup_rows.dart';
import '../widgets/service_list.dart';

BackupStep addPlaceStep(BackupNav nav) =>
    (title: (l10n) => l10n.backupAddPlace, page: AddPlacePage(nav: nav));

/// The accounts backups go to already.
Set<String> usedAccounts() => {
  for (final p in BackupPlaces.shared.places)
    if (p.kind == PlaceKind.cloud) p.where.ref,
};

/// Whether another place than [but] saves to [where]; says so.
Future<bool> placeTaken(
  BackupNav nav,
  AppLocalizations l10n,
  BackupWhere where, {
  String? but,
}) async {
  final there = await BackupPlaces.shared.placeAt(where, but: but);
  if (there == null) return false;
  nav.toast(l10n.backupPlaceTaken(placeName(l10n, there)));
  return true;
}

/// Add a place: a cloud service (signed in to first), a folder, or this
/// device. The first backup starts at once.
class AddPlacePage extends StatelessWidget {
  const AddPlacePage({required this.nav, super.key});

  final BackupNav nav;

  Future<void> _add(AppLocalizations l10n, BackupWhere where) async {
    if (await placeTaken(nav, l10n, where)) return;
    BackupPlaces.shared.add(where);
    nav.home();
  }

  Future<void> _folder(AppLocalizations l10n) async {
    final path = await getDirectoryPath();
    if (path != null) await _add(l10n, (kind: PlaceKind.folder, ref: path));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final here = BackupPlaces.shared.places.any(
      (p) => p.kind == PlaceKind.device,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ServiceList(
          title: l10n.backupInCloud,
          used: usedAccounts(),
          onAccount: (a) =>
              unawaited(_add(l10n, (kind: PlaceKind.cloud, ref: a.id))),
        ),
        if (PlaceDrives.canChooseFolder || !here)
          SettingsGroup(
            title: l10n.backupNotInCloud,
            rows: [
              if (PlaceDrives.canChooseFolder)
                BackupRow(
                  icon: TablerIcons.folder,
                  label: l10n.backupFolderPlace,
                  note: l10n.backupFolderPlaceNote,
                  onTap: () => unawaited(_folder(l10n)),
                ),
              if (!here)
                BackupRow(
                  icon: TablerIcons.device_tablet,
                  label: l10n.backupThisDevice,
                  note: l10n.backupThisDeviceNote,
                  onTap: () =>
                      unawaited(_add(l10n, (kind: PlaceKind.device, ref: ''))),
                ),
            ],
          ),
      ],
    );
  }
}
