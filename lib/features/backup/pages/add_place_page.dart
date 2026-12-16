import 'package:file_selector/file_selector.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../reader/settings/settings_rows.dart';
import '../backup_nav.dart';
import '../places/backup_places.dart';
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

/// Add a place: a cloud service (signed in to first), a folder, or this
/// device. The first backup starts at once.
class AddPlacePage extends StatelessWidget {
  const AddPlacePage({required this.nav, super.key});

  final BackupNav nav;

  void _add(BackupWhere where) {
    BackupPlaces.shared.add(where);
    nav.home();
  }

  Future<void> _folder() async {
    final path = await getDirectoryPath();
    if (path != null) _add((kind: PlaceKind.folder, ref: path));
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
          onAccount: (a) => _add((kind: PlaceKind.cloud, ref: a.id)),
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
                  onTap: _folder,
                ),
              if (!here)
                BackupRow(
                  icon: TablerIcons.device_tablet,
                  label: l10n.backupThisDevice,
                  note: l10n.backupThisDeviceNote,
                  onTap: () => _add((kind: PlaceKind.device, ref: '')),
                ),
            ],
          ),
      ],
    );
  }
}
