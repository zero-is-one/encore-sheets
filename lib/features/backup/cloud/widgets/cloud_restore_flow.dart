import 'dart:async';

import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/friendly_error.dart';
import '../../../../core/l10n/l10n.dart';
import '../../../../core/library/library.dart';
import '../../../../core/theme/encore_colors.dart';
import '../../../../core/theme/encore_theme.dart';
import '../../../../core/widgets/encore_widgets.dart';
import '../../../import/cloud/cloud_service.dart';
import '../../widgets/inline_confirm.dart';
import '../cloud_backup.dart';
import '../cloud_backup_folder.dart';
import '../cloud_backup_texts.dart';
import '../cloud_restore.dart';
import 'cloud_backup_list.dart';
import 'cloud_hero.dart';
import 'cloud_service_list.dart';

/// Restoring from the cloud, step by step: where the backup is, the
/// newest one found (or another), and bringing it back. Over a library
/// that has scores it asks first, and opens the restored one at once;
/// into an empty one it shows the PDFs arriving, with Open library.
class CloudRestoreFlow extends StatefulWidget {
  const CloudRestoreFlow({
    required this.onCancel,
    required this.onOpen,
    required this.onFile,
    this.from,
    this.onBusy,
    super.key,
  });

  /// The account to look in first; null asks where.
  final CloudAccount? from;

  /// Not now.
  final VoidCallback onCancel;

  /// The library was replaced: reload it and go there.
  final VoidCallback onOpen;

  /// "A backup file" was chosen.
  final VoidCallback onFile;

  /// Told when the library is being replaced, and nothing may close this;
  /// false again only if that failed.
  final ValueChanged<bool>? onBusy;

  @override
  State<CloudRestoreFlow> createState() => _CloudRestoreFlowState();
}

enum _Step { where, looking, found, starting, ready }

class _CloudRestoreFlowState extends State<CloudRestoreFlow> {
  _Step _step = _Step.where;
  CloudAccount? _account;

  /// The backups found, newest first.
  List<CloudBackupInfo> _backups = const [];
  CloudBackupInfo? _chosen;
  bool _listing = false;
  bool _asking = false;

  /// Why looking, or restoring, failed.
  Object? _error;

  @override
  void initState() {
    super.initState();
    if (widget.from case final a?) unawaited(_look(a));
  }

  Future<void> _look(CloudAccount account) async {
    setState(() {
      _account = account;
      _step = _Step.looking;
      _error = null;
      _listing = _asking = false;
    });
    try {
      final folder = await CloudBackup.shared.openFolder(account);
      final found = await folder.list();
      if (!mounted || _account != account) return;
      setState(() {
        _backups = found;
        _chosen = found.firstOrNull;
        _step = _Step.found;
      });
    } on Object catch (e) {
      debugPrint('Could not look for backups: $e');
      if (!mounted || _account != account) return;
      setState(() {
        _error = e;
        _backups = const [];
        _chosen = null;
        _step = _Step.found;
      });
    }
  }

  Future<void> _restore() async {
    final account = _account;
    final chosen = _chosen;
    if (account == null || chosen == null) return;
    final replaces = Library.shared.scores.isNotEmpty;
    setState(() {
      _step = _Step.starting;
      _asking = false;
      _error = null;
    });
    widget.onBusy?.call(true);
    try {
      await CloudRestore.shared.start(account, chosen);
      if (!mounted) return;
      if (replaces || !CloudRestore.shared.active) return widget.onOpen();
      setState(() => _step = _Step.ready);
    } on Object catch (e) {
      debugPrint('Could not restore: $e');
      if (!mounted) return;
      setState(() {
        _error = e;
        _step = _Step.found;
      });
      widget.onBusy?.call(false);
    }
  }

  void _elsewhere() => setState(() {
    _account = null;
    _step = _Step.where;
  });

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const SizedBox(height: 16),
      ...switch (_step) {
        _Step.where => _where(context),
        _Step.looking => _waiting(context.l10n.cloudRestoreLooking),
        _Step.starting => _waiting(context.l10n.cloudRestoreStarting),
        _Step.found when _error != null && _chosen == null => _failed(context),
        _Step.found when _chosen == null => _none(context),
        _Step.found => _found(context, _chosen!),
        _Step.ready => _ready(context),
      },
    ],
  );

  List<Widget> _where(BuildContext context) {
    final l10n = context.l10n;
    return [
      _Heading(l10n.cloudRestoreWhere, l10n.cloudRestoreWhereBody),
      CloudServiceList(
        title: l10n.cloudBackupWhere,
        onAccount: _look,
        onFile: widget.onFile,
      ),
    ];
  }

  List<Widget> _waiting(String text) => [
    const SizedBox(height: 28),
    const Center(child: CircularProgressIndicator(color: EncoreColors.amber)),
    const SizedBox(height: 16),
    Semantics(
      liveRegion: true,
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: EncoreText.sans(size: TextSize.subhead),
      ),
    ),
    const SizedBox(height: 28),
  ];

  String _errorText(AppLocalizations l10n) =>
      cloudRestoreErrorText(l10n, _error!, _account!.service) ??
      friendlyError(l10n, _error!);

  List<Widget> _failed(BuildContext context) {
    final l10n = context.l10n;
    return [
      _ErrorLine(_errorText(l10n)),
      _buttons([
        _soft(l10n.cloudRestoreElsewhere, _elsewhere),
        _amber(l10n.commonRetry, () => unawaited(_look(_account!))),
      ]),
    ];
  }

  List<Widget> _none(BuildContext context) {
    final l10n = context.l10n;
    final a = _account!;
    return [
      _Heading(
        l10n.cloudRestoreNone,
        l10n.cloudRestoreNoneBody(
          a.name.isEmpty ? a.service.label(l10n) : a.name,
        ),
      ),
      _buttons([
        _soft(l10n.cloudPromptLater, widget.onCancel),
        _amber(l10n.cloudRestoreElsewhere, _elsewhere),
      ]),
    ];
  }

  List<Widget> _found(BuildContext context, CloudBackupInfo chosen) {
    final l10n = context.l10n;
    return [
      if (_error != null) ...[
        _ErrorLine(_errorText(l10n)),
        const SizedBox(height: 16),
      ],
      _Heading(l10n.cloudRestoreFound, _account!.service.label(l10n)),
      if (_listing)
        CloudBackupList(
          backups: _backups,
          chosen: chosen,
          onChoose: (b) => setState(() {
            _chosen = b;
            _error = null;
            // Back to the one chosen, with Restore under it: the list can be
            // long.
            _listing = false;
          }),
        )
      else
        CloudBackupSummary(backup: chosen),
      const SizedBox(height: 8),
      Wrap(
        spacing: 8,
        children: [
          if (!_listing && _backups.length > 1)
            _link(
              l10n.cloudRestoreAnother,
              () => setState(() => _listing = true),
            ),
          _link(l10n.cloudRestoreElsewhere, _elsewhere),
        ],
      ),
      if (_asking) ...[
        const SizedBox(height: 12),
        InlineConfirm(
          message: l10n.cloudRestoreReplaces,
          confirmLabel: l10n.cloudRestoreReplace,
          destructive: true,
          onCancel: () => setState(() => _asking = false),
          onConfirm: () => unawaited(_restore()),
        ),
      ] else
        _buttons([
          _soft(l10n.cloudPromptLater, widget.onCancel),
          _amber(
            l10n.backupRestore,
            Library.shared.scores.isEmpty
                ? () => unawaited(_restore())
                : () => setState(() => _asking = true),
          ),
        ]),
    ];
  }

  List<Widget> _ready(BuildContext context) {
    final l10n = context.l10n;
    final restore = CloudRestore.shared;
    return [
      _Heading(l10n.cloudRestoreReady, l10n.cloudRestoreReadyBody),
      const SizedBox(height: 16),
      ListenableBuilder(
        listenable: restore,
        builder: (context, _) => CloudProgress(
          value: restore.progress,
          text: restore.error == null
              ? l10n.cloudRestoreProgress(restore.doneFiles, restore.totalFiles)
              : l10n.cloudRestoreStopped,
        ),
      ),
      _buttons([_amber(l10n.cloudRestoreOpen, widget.onOpen)]),
    ];
  }

  static Widget _buttons(List<Widget> children) => Padding(
    padding: const EdgeInsets.only(top: 20),
    child: Wrap(
      alignment: WrapAlignment.end,
      spacing: 8,
      runSpacing: 8,
      children: children,
    ),
  );

  static Widget _amber(String label, VoidCallback onTap) =>
      AmberButton(label: label, onTap: onTap, height: 44, radius: 12);

  static Widget _soft(String label, VoidCallback onTap) =>
      SoftButton(label: label, onTap: onTap, height: 44, radius: 12);

  static Widget _link(String label, VoidCallback onTap) => Tap(
    onTap: onTap,
    radius: 8,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 12),
      child: Text(
        label,
        style: EncoreText.sans(
          size: TextSize.callout,
          color: EncoreColors.amber,
        ),
      ),
    ),
  );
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
