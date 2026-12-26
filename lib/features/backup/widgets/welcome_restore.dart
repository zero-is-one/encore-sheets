import 'dart:async';

import 'package:file_selector/file_selector.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/friendly_error.dart';
import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../../reader/settings/settings_rows.dart';
import '../../report/problem_messages.dart';
import '../backup_actions.dart';
import '../backup_labels.dart';
import '../places/backup_folder.dart';
import '../places/backup_places.dart';
import '../places/backup_texts.dart';
import '../places/copy_groups.dart';
import '../places/library_restore.dart';
import '../places/place_drives.dart';
import 'backup_hero.dart';
import 'backup_rows.dart';
import 'copy_list.dart';
import 'service_list.dart';

/// Restoring on a new device, step by step: where the backup is, the
/// newest one found (or another), and bringing it back, with the PDFs
/// arriving and Open library.
class WelcomeRestore extends StatefulWidget {
  const WelcomeRestore({
    required this.onCancel,
    required this.onOpen,
    required this.onFile,
    this.from,
    this.onBusy,
    super.key,
  });

  /// Where to look first; null asks.
  final BackupWhere? from;

  /// Not now.
  final VoidCallback onCancel;

  /// The library was replaced, and reloaded: go there.
  final VoidCallback onOpen;

  /// "A backup file" was chosen.
  final VoidCallback onFile;

  /// Told when the library is being replaced, and nothing may close this;
  /// false again only if that failed.
  final ValueChanged<bool>? onBusy;

  @override
  State<WelcomeRestore> createState() => _WelcomeRestoreState();
}

enum _Step { where, looking, found, starting, ready }

class _WelcomeRestoreState extends State<WelcomeRestore> {
  _Step _step = _Step.where;
  BackupWhere? _where;

  /// The backups found.
  List<CopyGroup> _backups = const [];
  BackupCopy? _chosen;
  bool _listing = false;

  /// Why looking, or restoring, failed.
  Object? _error;

  /// What the place looked in is called.
  String _name(AppLocalizations l10n) => placeName(l10n, _placeAt(_where!));

  static BackupPlace _placeAt(BackupWhere where) =>
      BackupPlace(id: '', where: where, since: DateTime.now());

  @override
  void initState() {
    super.initState();
    if (widget.from case final from?) unawaited(_look(from));
  }

  Future<void> _look(BackupWhere where) async {
    setState(() {
      _where = where;
      _step = _Step.looking;
      _error = null;
      _listing = false;
    });
    var found = const <BackupCopy>[];
    Object? error;
    try {
      found = await (await BackupPlaces.shared.openFolder(where)).list();
    } on Object catch (e) {
      debugPrint('Could not look for backups: $e');
      error = e;
    }
    if (!mounted || _where != where) return;
    setState(() {
      _error = error;
      _backups = groupCopies({_placeAt(where): found});
      final now = DateTime.now();
      // One dated later was made while the clock was ahead.
      _chosen =
          found.where((c) => !c.made.isAfter(now)).firstOrNull ??
          found.firstOrNull;
      _step = _Step.found;
    });
  }

  Future<void> _restore() async {
    final where = _where;
    final chosen = _chosen;
    if (where == null || chosen == null) return;
    final navigator = Navigator.of(context, rootNavigator: true);
    setState(() {
      _step = _Step.starting;
      _error = null;
    });
    widget.onBusy?.call(true);
    try {
      await LibraryRestore.shared.start(where, chosen);
      await reloadSaved();
      // A link or a file took this screen's place: what it shows is of the
      // library before.
      if (!mounted) return await openRestored(navigator);
      if (!LibraryRestore.shared.active) return widget.onOpen();
      setState(() => _step = _Step.ready);
    } on Object catch (e) {
      debugPrint('Could not restore: $e');
      if (!mounted) return;
      // Another may have taken its place since: chosen anew, from what's
      // there now.
      final lost = e is BackupFileLost;
      if (lost) await _look(where);
      if (!mounted) return;
      setState(() {
        if (!lost || _error == null) _error = e;
        _listing = lost;
        _step = _Step.found;
      });
      widget.onBusy?.call(false);
    }
  }

  void _elsewhere() => setState(() {
    _where = null;
    _step = _Step.where;
  });

  Future<void> _folder() async {
    final path = await getDirectoryPath();
    if (path != null && mounted) {
      await _look((kind: PlaceKind.folder, ref: path));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 16),
        ...switch (_step) {
          _Step.where => _asking(l10n),
          _Step.looking => [BackupWaiting(l10n.cloudRestoreLooking)],
          _Step.starting => [BackupWaiting(l10n.cloudRestoreStarting)],
          _Step.found when _error != null && _chosen == null => _failed(l10n),
          _Step.found when _chosen == null => _none(l10n),
          _Step.found => _found(l10n, _chosen!),
          _Step.ready => _ready(l10n),
        },
      ],
    );
  }

  List<Widget> _asking(AppLocalizations l10n) => [
    _Heading(l10n.cloudRestoreWhere, l10n.cloudRestoreWhereBody),
    ServiceList(
      title: l10n.backupInCloud,
      onAccount: (a) => _look((kind: PlaceKind.cloud, ref: a.id)),
      onFolder: PlaceDrives.canChooseFolder ? () => unawaited(_folder()) : null,
      onFile: widget.onFile,
    ),
  ];

  String _errorText(AppLocalizations l10n) =>
      restoreErrorText(l10n, _error!, _where) ?? friendlyError(l10n, _error!);

  List<Widget> _failed(AppLocalizations l10n) => [
    _ErrorLine(_errorText(l10n)),
    ReportLink('restoring at first launch', _error),
    BackupButtons([
      softButton(l10n.cloudRestoreElsewhere, _elsewhere),
      amberButton(l10n.commonRetry, () => unawaited(_look(_where!))),
    ]),
  ];

  List<Widget> _none(AppLocalizations l10n) {
    final account = BackupPlaces.accountOf(_where!)?.name ?? '';
    return [
      _Heading(
        l10n.cloudRestoreNone,
        _where!.kind == PlaceKind.folder
            ? l10n.backupElsewhereNone
            : l10n.cloudRestoreNoneBody(
                account.isEmpty ? _name(l10n) : account,
              ),
      ),
      BackupButtons([
        softButton(l10n.cloudPromptLater, widget.onCancel),
        amberButton(l10n.cloudRestoreElsewhere, _elsewhere),
      ]),
    ];
  }

  List<Widget> _found(AppLocalizations l10n, BackupCopy chosen) => [
    if (_error != null) ...[
      _ErrorLine(_errorText(l10n)),
      ReportLink('restoring at first launch', _error),
      const SizedBox(height: 16),
    ],
    _Heading(l10n.cloudRestoreFound, _name(l10n)),
    if (_listing)
      CopyList(
        groups: _backups,
        showPlaces: false,
        onOpen: (g) => setState(() {
          _chosen = g.copy;
          _error = null;
          _listing = false;
        }),
      )
    else
      SettingsGroup(
        title: chosen.deviceName.toUpperCase(),
        rows: [
          BackupRow(
            icon: TablerIcons.history,
            label: backupTime(l10n, chosen.made),
            note: l10n.cloudBackupHolds(
              l10n.backupScoresSetlists(
                l10n.commonScoreCount(chosen.scores),
                l10n.cloudRestoreSetlists(chosen.setlists),
              ),
              formatBytes(chosen.bytes, l10n.localeName),
            ),
          ),
        ],
      ),
    const SizedBox(height: 8),
    Wrap(
      spacing: 8,
      children: [
        if (!_listing && _backups.length > 1)
          BackupLink(
            l10n.cloudRestoreAnother,
            () => setState(() => _listing = true),
          ),
        BackupLink(l10n.cloudRestoreElsewhere, _elsewhere),
      ],
    ),
    BackupButtons([
      softButton(l10n.cloudPromptLater, widget.onCancel),
      // Not the newest one, unasked, in place of a lost one.
      if (!_listing || _error == null)
        amberButton(l10n.backupRestore, () => unawaited(_restore())),
    ]),
  ];

  List<Widget> _ready(AppLocalizations l10n) {
    final restore = LibraryRestore.shared;
    return [
      ListenableBuilder(
        listenable: restore,
        builder: (context, _) => restore.incomplete
            ? _Heading(l10n.cloudRestoreIncomplete, l10n.cloudRestoreLost)
            : _Heading(l10n.cloudRestoreReady, l10n.cloudRestoreReadyBody),
      ),
      const SizedBox(height: 16),
      ListenableBuilder(
        listenable: restore,
        builder: (context, _) => BackupProgress(
          value: restore.progress,
          text: restore.error == null
              ? l10n.cloudRestoreProgress(restore.doneFiles, restore.totalFiles)
              : l10n.cloudRestoreStopped,
        ),
      ),
      BackupButtons([amberButton(l10n.cloudRestoreOpen, widget.onOpen)]),
    ];
  }
}

class _Heading extends StatelessWidget {
  const _Heading(this.title, this.body);

  final String title;
  final String body;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    spacing: 4,
    children: [
      Text(
        title,
        style: EncoreText.sans(size: TextSize.title, weight: FontWeight.w600),
      ),
      Text(
        body,
        style: EncoreText.sans(
          size: TextSize.callout,
          height: 1.45,
          color: EncoreColors.textSecondary,
        ),
      ),
    ],
  );
}

class _ErrorLine extends StatelessWidget {
  const _ErrorLine(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 12,
      children: [
        const AppIcon(
          TablerIcons.alert_circle,
          size: 18,
          color: EncoreColors.rose,
        ),
        Expanded(
          child: Text(
            text,
            style: EncoreText.sans(size: TextSize.body, height: 1.4),
          ),
        ),
      ],
    ),
  );
}
