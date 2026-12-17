import 'dart:async';

import 'package:file_selector/file_selector.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/friendly_error.dart';
import '../../../core/l10n/l10n.dart';
import '../../../core/storage/backup.dart';
import '../../../core/theme/encore_colors.dart';
import '../../report/problem_messages.dart';
import '../backup_actions.dart';
import '../backup_nav.dart';
import '../places/backup_places.dart';
import '../places/backup_texts.dart';
import '../places/copy_groups.dart';
import '../places/place_drives.dart';
import '../widgets/backup_rows.dart';
import '../widgets/copy_list.dart';
import '../widgets/service_list.dart';
import 'add_place_page.dart';
import 'restore_page.dart';

BackupStep elsewhereStep(BackupNav nav) =>
    (title: (l10n) => l10n.backupElsewhereTitle, page: ElsewherePage(nav: nav));

/// Restoring from somewhere that isn't one of the places: another account,
/// a folder, or a backup file.
class ElsewherePage extends StatelessWidget {
  const ElsewherePage({required this.nav, super.key});

  final BackupNav nav;

  void _look(BackupWhere where) => nav.push((
    title: (l10n) => placeName(l10n, _placeAt(where)),
    page: _FoundPage(nav: nav, where: where),
  ));

  Future<void> _folder() async {
    final path = await getDirectoryPath();
    if (path != null) _look((kind: PlaceKind.folder, ref: path));
  }

  Future<void> _file(BuildContext context) async {
    final l10n = context.l10n;
    final overlay = appOverlay(context);
    try {
      final file = await pickBackup();
      if (file == null) return;
      final info = await Backups.infoOf(file);
      nav.push(
        restoreFileStep(nav, file, parts: info.parts, scores: info.scores),
      );
    } on Object catch (e, stack) {
      showProblemToast(
        overlay,
        'opening a backup file',
        e,
        stack,
        l10n.backupRestoreFailed,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return ServiceList(
      title: l10n.cloudRestoreWhere.toUpperCase(),
      used: usedAccounts(),
      onAccount: (a) => _look((kind: PlaceKind.cloud, ref: a.id)),
      onFolder: PlaceDrives.canChooseFolder ? () => unawaited(_folder()) : null,
      onFile: () => unawaited(_file(context)),
    );
  }
}

/// [where] as a place, though nothing is backed up to it.
BackupPlace _placeAt(BackupWhere where) =>
    BackupPlace(id: '', where: where, since: DateTime.now());

/// The backups found in an account or a folder.
class _FoundPage extends StatefulWidget {
  const _FoundPage({required this.nav, required this.where});

  final BackupNav nav;
  final BackupWhere where;

  @override
  State<_FoundPage> createState() => _FoundPageState();
}

class _FoundPageState extends State<_FoundPage> {
  List<CopyGroup>? _found;
  Object? _error;

  @override
  void initState() {
    super.initState();
    unawaited(_look());
  }

  Future<void> _look() async {
    setState(() => _error = null);
    try {
      final folder = await BackupPlaces.shared.openFolder(widget.where);
      final found = groupCopies({_placeAt(widget.where): await folder.list()});
      if (mounted) setState(() => _found = found);
    } on Object catch (e) {
      debugPrint('Could not look for backups: $e');
      if (mounted) setState(() => _error = e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    if (_error case final e?) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          BackupText(
            restoreErrorText(l10n, e, widget.where) ?? friendlyError(l10n, e),
            color: EncoreColors.rose,
          ),
          ReportLink('looking for backups', e),
          BackupButtons([
            amberButton(l10n.commonRetry, () => unawaited(_look())),
          ]),
        ],
      );
    }
    final found = _found;
    if (found == null) return BackupWaiting(l10n.cloudRestoreLooking);
    if (found.isEmpty) return BackupText(l10n.backupElsewhereNone);
    return CopyList(
      groups: found,
      showPlaces: false,
      onOpen: (g) => widget.nav.push(restoreStep(widget.nav, g)),
    );
  }
}
