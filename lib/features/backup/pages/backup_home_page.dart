import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../../reader/settings/settings_rows.dart';
import '../../share/widgets/text_segmented.dart';
import '../backup_nav.dart';
import '../places/backup_places.dart';
import '../places/backup_texts.dart';
import '../places/copy_groups.dart';
import '../widgets/backup_rows.dart';
import '../widgets/copy_list.dart';
import '../widgets/library_status.dart';
import 'add_place_page.dart';
import 'elsewhere_page.dart';
import 'place_page.dart';
import 'restore_page.dart';
import 'save_file_page.dart';

/// The first page of the Backup card. Back up: how the library stands,
/// each place it's backed up to, and saving it to a file. Restore: every
/// copy there is, wherever it is.
class BackupHomePage extends StatelessWidget {
  const BackupHomePage({
    required this.nav,
    required this.tab,
    required this.onTab,
    super.key,
  });

  final BackupNav nav;
  final int tab;
  final ValueChanged<int> onTab;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return ListenableBuilder(
      listenable: Listenable.merge([BackupPlaces.shared, nav.finder]),
      builder: (context, _) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 16),
          TextSegmented(
            options: [l10n.backupTabBackUp, l10n.backupRestore],
            selected: tab,
            onSelect: onTab,
          ),
          if (tab == 0) ..._backUp(l10n) else ..._restore(l10n),
        ],
      ),
    );
  }

  List<Widget> _backUp(AppLocalizations l10n) {
    final places = BackupPlaces.shared.places;
    void add() => nav.push(addPlaceStep(nav));
    return [
      const SizedBox(height: 14),
      LibraryStatus(nav: nav, onAdd: add),
      if (places.isNotEmpty)
        SettingsGroup(
          title: l10n.backupPlaces,
          rows: [
            for (final p in places)
              _PlaceRow(place: p, onTap: () => nav.push(placeStep(nav, p.id))),
            BackupRow(
              icon: TablerIcons.plus,
              label: l10n.backupAddPlace,
              onTap: add,
            ),
          ],
        ),
      BackupBox(
        top: 14,
        rows: [
          BackupRow(
            icon: TablerIcons.file_zip,
            label: l10n.backupSaveFile,
            note: l10n.backupSaveFileNote,
            onTap: () => nav.push(saveFileStep(nav)),
          ),
        ],
      ),
    ];
  }

  List<Widget> _restore(AppLocalizations l10n) {
    final finder = nav.finder;
    final groups = groupCopies(finder.found);
    return [
      if (groups.isNotEmpty)
        CopyList(groups: groups, onOpen: (g) => nav.push(restoreStep(nav, g)))
      else if (finder.looking)
        BackupWaiting(l10n.cloudRestoreLooking)
      else
        BackupText(l10n.backupNothingToRestore),
      if (groups.isNotEmpty && finder.looking)
        Padding(
          padding: const EdgeInsets.only(top: 10),
          child: LinearProgressIndicator(
            minHeight: 2,
            color: EncoreColors.amber,
            backgroundColor: EncoreColors.fillActive,
          ),
        ),
      for (final p in finder.failed)
        BackupText(
          l10n.backupPlaceUnread(placeName(l10n, p)),
          color: EncoreColors.textTertiary,
          top: 10,
        ),
      BackupBox(
        top: 14,
        rows: [
          BackupRow(
            icon: TablerIcons.folder_open,
            label: l10n.backupElsewhere,
            note: l10n.backupElsewhereNote,
            onTap: () => nav.push(elsewhereStep(nav)),
          ),
        ],
      ),
    ];
  }
}

/// A place: how it stands, with the progress of its first backup.
class _PlaceRow extends StatelessWidget {
  const _PlaceRow({required this.place, required this.onTap});

  final BackupPlace place;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final backup = BackupPlaces.shared;
    final state = BackupPlaces.stateOf(place);
    final first =
        backup.running == place.id &&
        (state == PlaceState.first || state == PlaceState.manual);
    final percent = first ? backup.progress : null;
    final (icon, color) = switch (state) {
      PlaceState.manual when first => (
        TablerIcons.cloud_upload,
        EncoreColors.waiting,
      ),
      PlaceState.manual => (TablerIcons.clock, EncoreColors.textTertiary),
      PlaceState.ok when place.skipped > 0 => (
        TablerIcons.alert_triangle,
        EncoreColors.attention,
      ),
      PlaceState.ok => (TablerIcons.check, EncoreColors.emerald),
      PlaceState.first => (TablerIcons.cloud_upload, EncoreColors.waiting),
      PlaceState.paused => (TablerIcons.player_pause, EncoreColors.waiting),
      PlaceState.wifi ||
      PlaceState.offline => (TablerIcons.clock, EncoreColors.waiting),
      PlaceState.failing => (TablerIcons.alert_circle, EncoreColors.rose),
    };
    final row = BackupRow(
      icon: placeIcon(place.where),
      label: placeName(l10n, place),
      note: placeStatus(l10n, place),
      alert: state == PlaceState.failing,
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 6,
        children: [
          AppIcon(icon, size: 15, color: color),
          if (percent != null)
            Text(
              l10n.backupPercent((percent * 100).floor()),
              style: EncoreText.sans(size: TextSize.footnote, color: color),
            ),
        ],
      ),
      onTap: onTap,
    );
    if (!first) return row;
    return Column(
      children: [
        row,
        Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(48, 0, 14, 12),
          child: FirstBackupProgress(place: place.id),
        ),
      ],
    );
  }
}
