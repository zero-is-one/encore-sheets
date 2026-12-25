import 'dart:async';

import 'package:file_selector/file_selector.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../backup_labels.dart';
import '../backup_nav.dart';
import '../places/backup_places.dart';
import '../places/backup_texts.dart';
import '../places/copy_groups.dart';
import '../places/library_restore.dart';
import '../places/place_drives.dart';
import '../widgets/backup_rows.dart';
import '../widgets/copy_list.dart';
import '../widgets/place_hero.dart';
import '../widgets/service_list.dart';
import 'add_place_page.dart';
import 'place_settings_pages.dart';
import 'restore_page.dart';

BackupStep placeStep(BackupNav nav, String id) => (
  title: (l10n) => switch (BackupPlaces.shared.byId(id)) {
    final p? => placeName(l10n, p),
    null => l10n.backupTitle,
  },
  page: PlacePage(nav: nav, id: id),
);

/// Builds [builder] on the place [id], again whenever a place changes;
/// nothing once it's removed.
class PlaceBuilder extends StatelessWidget {
  const PlaceBuilder({required this.id, required this.builder, super.key});

  final String id;
  final Widget Function(BuildContext context, BackupPlace place) builder;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: BackupPlaces.shared,
    builder: (context, _) => switch (BackupPlaces.shared.byId(id)) {
      final p? => builder(context, p),
      null => const SizedBox.shrink(),
    },
  );
}

/// Everything about one place: how it stands, how many older copies it
/// keeps, what goes in, the copies there, where it is, and removing it.
class PlacePage extends StatelessWidget {
  const PlacePage({required this.nav, required this.id, super.key});

  final BackupNav nav;
  final String id;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: nav.finder,
    builder: (context, _) => PlaceBuilder(id: id, builder: _page),
  );

  Widget _page(BuildContext context, BackupPlace place) {
    final l10n = context.l10n;
    final copies = groupCopies({place: nav.finder.of(id)});
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 16),
        PlaceHero(nav: nav, place: place),
        BackupBox(
          rows: [
            BackupRow(
              icon: TablerIcons.clock,
              label: l10n.backupSchedule,
              note: placeSchedule(l10n, place),
              onTap: () => nav.push((
                title: (l10n) => l10n.backupSchedule,
                page: SchedulePage(id: id),
              )),
            ),
            BackupRow(
              icon: TablerIcons.archive,
              label: l10n.backupGoesIn,
              note: placeHolds(l10n, place),
              onTap: () => nav.push((
                title: (l10n) => l10n.backupGoesIn,
                page: ContentsPage(nav: nav, id: id),
              )),
            ),
            BackupRow(
              icon: TablerIcons.history,
              label: l10n.backupCopiesHere,
              note: nav.finder.unread(id)
                  ? l10n.backupPlaceUnread(placeName(l10n, place))
                  : nav.finder.waiting(id)
                  ? ''
                  : copies.isEmpty
                  ? l10n.backupNoCopies
                  : l10n.backupCopiesCount(copies.length - 1),
              onTap: copies.isEmpty
                  ? null
                  : () => nav.push((
                      title: (l10n) => l10n.backupCopiesHere,
                      page: _CopiesPage(nav: nav, id: id),
                    )),
            ),
          ],
        ),
        BackupBox(
          rows: [
            if (place.kind == PlaceKind.cloud) ...[
              BackupRow(
                icon: TablerIcons.user,
                label: l10n.cloudBackupChangeAccount,
                onTap: _changeAccount,
              ),
              BackupRow(
                icon: TablerIcons.antenna_bars_5,
                label: l10n.cloudBackupCellular,
                note: l10n.backupCellularNote,
                toggle: place.cellular,
                onTap: () => BackupPlaces.shared.change(
                  id,
                  (p) => p.cellular = !p.cellular,
                  now:
                      !place.manual && !place.cellular && place.problem != null,
                  contents: false,
                ),
              ),
            ] else
              _SaveTo(
                place: place,
                onTap: PlaceDrives.canChooseFolder
                    ? () => unawaited(_chooseFolder(l10n))
                    : null,
              ),
          ],
        ),
        BackupBox(
          rows: [
            BackupRow(
              icon: TablerIcons.x,
              label: l10n.backupRemovePlace,
              note: l10n.backupRemoveNote,
              onTap: () => nav.push((
                title: (l10n) => l10n.backupRemoveTitle(switch (BackupPlaces
                    .shared
                    .byId(id)) {
                  final p? => placeName(l10n, p),
                  null => '',
                }),
                page: RemovePlacePage(nav: nav, id: id),
              )),
            ),
          ],
        ),
      ],
    );
  }

  void _changeAccount() => nav.push((
    title: (l10n) => l10n.cloudBackupChangeAccount,
    page: Builder(
      builder: (context) => ServiceList(
        title: context.l10n.backupInCloud,
        used: usedAccounts(),
        onAccount: (a) async {
          final where = (kind: PlaceKind.cloud, ref: a.id);
          if (await placeTaken(nav, context.l10n, where, but: id)) return;
          BackupPlaces.shared.move(id, where);
          unawaited(LibraryRestore.shared.resume());
          nav.pop();
          unawaited(nav.finder.look());
        },
      ),
    ),
  ));

  Future<void> _chooseFolder(AppLocalizations l10n) async {
    final path = await getDirectoryPath();
    final kind = BackupPlaces.shared.byId(id)?.kind;
    if (path == null || kind == null) return;
    final where = (kind: kind, ref: path);
    if (await placeTaken(nav, l10n, where, but: id)) return;
    BackupPlaces.shared.move(id, where);
    unawaited(LibraryRestore.shared.resume());
    unawaited(nav.finder.look());
  }
}

/// "Save to", with the folder; another can be chosen when [onTap] is
/// given.
class _SaveTo extends StatefulWidget {
  const _SaveTo({required this.place, this.onTap});

  final BackupPlace place;
  final VoidCallback? onTap;

  @override
  State<_SaveTo> createState() => _SaveToState();
}

class _SaveToState extends State<_SaveTo> {
  BackupWhere? _of;
  String _folder = '';

  Future<void> _find(BackupWhere where) async {
    _of = where;
    var path = where.ref;
    if (where.kind == PlaceKind.device) {
      try {
        path = (await PlaceDrives.deviceFolder(path)).path;
      } on Object catch (e) {
        debugPrint('No backups folder: $e');
      }
    }
    if (mounted && _of == where) setState(() => _folder = path);
  }

  @override
  Widget build(BuildContext context) {
    final where = widget.place.where;
    if (_of != where) unawaited(_find(where));
    return BackupRow(
      icon: TablerIcons.folder,
      label: context.l10n.backupSaveTo,
      note: folderLabel(_folder),
      onTap: widget.onTap,
    );
  }
}

/// The copies in one place.
class _CopiesPage extends StatelessWidget {
  const _CopiesPage({required this.nav, required this.id});

  final BackupNav nav;
  final String id;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: nav.finder,
    builder: (context, _) => PlaceBuilder(
      id: id,
      builder: (context, place) {
        final l10n = context.l10n;
        final groups = groupCopies({place: nav.finder.of(id)});
        if (nav.finder.waiting(id)) {
          return BackupWaiting(l10n.cloudRestoreLooking);
        }
        final unread = nav.finder.unread(id);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (groups.isNotEmpty)
              CopyList(
                groups: groups,
                showPlaces: false,
                onOpen: (g) => nav.push(restoreStep(nav, g)),
              )
            else if (!unread)
              BackupText(l10n.backupNoCopies),
            // What was found before still shows.
            if (unread)
              BackupText(
                l10n.backupPlaceUnread(placeName(l10n, place)),
                color: EncoreColors.textTertiary,
              ),
          ],
        );
      },
    ),
  );
}
