import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../core/storage/auto_backup.dart';
import '../../../../core/theme/encore_colors.dart';
import '../../../../core/theme/encore_theme.dart';
import '../../../../core/widgets/encore_widgets.dart';
import '../../../import/cloud/cloud_accounts.dart';
import '../../../import/cloud/cloud_connect.dart';
import '../../../import/cloud/cloud_service.dart';
import '../../../reader/settings/settings_rows.dart';
import '../../backup_actions.dart';
import '../../backup_labels.dart';
import '../../widgets/backup_every_row.dart';
import '../cloud_backup.dart';
import '../cloud_backup_texts.dart';
import '../cloud_restore.dart';
import 'cloud_hero.dart';
import 'cloud_service_list.dart';

/// The Backup card's first page. Before cloud backup is set up: what it's
/// for, and the services to choose from. After: how it stands, then its
/// settings, in two columns when [wide].
class CloudBackupView extends StatelessWidget {
  const CloudBackupView({
    required this.auto,
    required this.wide,
    required this.libraryBytes,
    required this.audioBytes,
    required this.onHide,
    required this.onAccount,
    required this.onRestore,
    required this.onFiles,
    super.key,
  });

  /// The backup files kept on this device.
  final AutoBackup auto;
  final bool wide;

  /// How big the library, and the recordings in it, are; null until
  /// measured.
  final int? libraryBytes;
  final int? audioBytes;

  /// Closes the card while the upload goes on.
  final VoidCallback onHide;

  /// Opens the list of services to change the account.
  final VoidCallback onAccount;
  final VoidCallback onRestore;

  /// Opens the page for backup files.
  final VoidCallback onFiles;

  static bool get _mobile =>
      defaultTargetPlatform == TargetPlatform.android ||
      defaultTargetPlatform == TargetPlatform.iOS;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([
      CloudBackup.shared,
      CloudRestore.shared,
      CloudAccounts.shared,
    ]),
    builder: (context, _) {
      final backup = CloudBackup.shared;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 20),
          if (!backup.setUp)
            ..._offer(context)
          else ...[
            _standing(context, backup),
            _settings(context, backup),
          ],
        ],
      );
    },
  );

  String _size(BuildContext context, int? bytes) => bytes == null
      ? backupSizePending
      : formatBytes(bytes, context.l10n.localeName);

  List<Widget> _offer(BuildContext context) {
    final l10n = context.l10n;
    return [
      CloudHero(
        icon: TablerIcons.cloud_upload,
        color: EncoreColors.amber,
        title: l10n.cloudBackupTitle,
        body: l10n.cloudBackupIntro(_size(context, libraryBytes)),
      ),
      CloudServiceList(
        title: l10n.cloudBackupWhere,
        onAccount: (a) => unawaited(CloudBackup.shared.switchTo(a)),
      ),
      SettingsGroup(
        title: auto.ownFolder ? l10n.cloudBackupMore : l10n.cloudBackupOnDevice,
        rows: [_filesRow(l10n)],
      ),
    ];
  }

  Widget _filesRow(AppLocalizations l10n) => SettingsRow(
    icon: TablerIcons.file_zip,
    label: auto.ownFolder
        ? l10n.backupOwnFolderTitle
        : l10n.cloudBackupLocalFiles,
    value: !auto.on
        ? l10n.cloudBackupOff
        : switch (auto.every) {
            BackupEvery.day => l10n.backupEveryDay,
            BackupEvery.week => l10n.backupEveryWeek,
            BackupEvery.month => l10n.backupEveryMonth,
          },
    opens: true,
    onTap: onFiles,
  );

  Widget _standing(BuildContext context, CloudBackup backup) {
    final l10n = context.l10n;
    final restore = CloudRestore.shared;
    final service = backup.account!.service;
    final name = service.label(l10n);

    if (restore.active) {
      return CloudHero(
        icon: TablerIcons.cloud_download,
        color: EncoreColors.amber,
        title: l10n.cloudRestoreOngoing,
        body: restore.error == null
            ? l10n.cloudRestoreOngoingBody
            : l10n.cloudRestoreStopped,
        progress: CloudProgress(
          value: restore.progress,
          text: l10n.cloudRestoreProgress(
            restore.doneFiles,
            restore.totalFiles,
          ),
        ),
        actions: [
          if (backup.account!.signedOut)
            _amber(l10n.cloudBackupSignIn, () => _signIn(context))
          else if (restore.error != null)
            _amber(l10n.commonRetry, () => unawaited(restore.resume())),
        ],
      );
    }
    final done = l10n.cloudBackupProgress(
      _size(context, backup.doneBytes),
      _size(context, backup.totalBytes),
    );
    if (backup.running) {
      return CloudHero(
        icon: TablerIcons.cloud_upload,
        color: EncoreColors.amber,
        title: l10n.cloudBackupRunning(name),
        body: l10n.cloudBackupRunningBody,
        progress: CloudProgress(
          value: backup.progress,
          text: backup.progress == null ? l10n.cloudBackupPreparing : done,
        ),
        actions: [
          _soft(l10n.cloudBackupPause, backup.paused ? null : backup.pause),
          _soft(l10n.cloudBackupHide, onHide),
        ],
      );
    }
    final last = backup.last;
    if (CloudBackup.libraryEmpty && !backup.failing) {
      return CloudHero(
        icon: TablerIcons.cloud_upload,
        color: EncoreColors.textPrimary,
        title: l10n.cloudBackupEmpty,
        body: last == null
            ? l10n.cloudBackupEmptyBody
            : l10n.cloudBackupEmptyKept(name),
      );
    }
    if (backup.paused && !backup.late) {
      return CloudHero(
        icon: TablerIcons.player_pause,
        color: EncoreColors.textPrimary,
        title: l10n.cloudBackupPaused,
        body: l10n.cloudBackupPausedBody,
        progress: backup.progress == null
            ? null
            : CloudProgress(value: backup.progress, text: done),
        actions: [_amber(l10n.cloudBackupResume, _run)],
      );
    }
    final problem = backup.problem;
    if (backup.failing) {
      final held = cloudHeldByPause(backup);
      return CloudHero(
        icon: TablerIcons.alert_circle,
        color: EncoreColors.rose,
        title: cloudFailingTitle(l10n, backup),
        body: held
            ? l10n.cloudBackupPausedBody
            : problem == null
            ? l10n.cloudBackupProblemLate
            : cloudProblemText(l10n, problem, service),
        actions: [
          if (problem != null && !problem.passing)
            _soft(l10n.cloudBackupChangeAccount, onAccount),
          // iCloud is turned on in the device's Settings, not here.
          if (problem == CloudBackupProblem.signedOut &&
              service != CloudService.iCloudDrive)
            _amber(l10n.cloudBackupSignIn, () => _signIn(context))
          else
            _amber(held ? l10n.cloudBackupResume : l10n.commonRetry, _run),
        ],
      );
    }
    final holds = last == null
        ? null
        : [
            l10n.cloudBackupLast(backupTime(l10n, last), name),
            l10n.cloudBackupHolds(
              l10n.commonScoreCount(backup.lastScores),
              _size(context, backup.lastBytes),
            ),
          ].join('\n');
    final skipped = last == null ? 0 : backup.lastSkipped;
    // Late, and about to be made: not well, not yet a warning.
    final due = last == null || backup.late;
    return CloudHero(
      icon: due
          ? TablerIcons.cloud_upload
          : skipped > 0
          ? TablerIcons.alert_circle
          : TablerIcons.check,
      color: due || skipped > 0 ? EncoreColors.amber : EncoreColors.emerald,
      title: last == null
          ? l10n.cloudBackupNone
          : backup.late
          ? cloudFailingTitle(l10n, backup)
          : skipped > 0
          ? l10n.cloudBackupDoneSkipped(skipped)
          : l10n.cloudBackupDone,
      // A problem that passes by itself is only said, not raised.
      body: [
        ?holds,
        if (skipped > 0) l10n.cloudBackupSkippedBody(skipped),
        if (problem != null)
          cloudProblemText(l10n, problem, service)
        else if (holds == null)
          name,
      ].join('\n'),
      actions: [_amber(l10n.cloudBackupNow, _run)],
    );
  }

  static void _run() => unawaited(CloudBackup.shared.run());

  static Future<void> _signIn(BuildContext context) async {
    final account = CloudBackup.shared.account;
    if (account == null) return;
    if (await reconnectCloud(context, account) == null) return;
    unawaited(CloudRestore.shared.resume());
    await CloudBackup.shared.run();
  }

  static Widget _amber(String label, VoidCallback? onTap) =>
      AmberButton(label: label, onTap: onTap, height: 40, radius: 12);

  static Widget _soft(String label, VoidCallback? onTap) =>
      SoftButton(label: label, onTap: onTap, height: 40, radius: 12);

  Widget _settings(BuildContext context, CloudBackup backup) {
    final l10n = context.l10n;
    final when = [
      SettingsGroup(
        title: l10n.cloudBackupHeader,
        rows: [
          SettingsRow(
            icon: TablerIcons.clock,
            label: l10n.backupAutoToggle,
            toggle: backup.on,
            onToggle: () => backup.on = !backup.on,
          ),
          if (backup.on)
            BackupEveryRow(
              every: backup.every,
              onSelect: (e) => backup.every = e,
            ),
          SettingsRow(
            icon: TablerIcons.user,
            label: l10n.cloudBackupAccount,
            value: backup.account!.service.label(l10n),
            opens: true,
            onTap: onAccount,
          ),
          if (_mobile)
            SettingsRow(
              icon: TablerIcons.antenna_bars_5,
              label: l10n.cloudBackupCellular,
              toggle: backup.cellular,
              onToggle: () => backup.cellular = !backup.cellular,
            ),
        ],
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(4, 8, 4, 0),
        child: Text(
          defaultTargetPlatform == TargetPlatform.android
              ? l10n.cloudBackupWhenAndroid
              : l10n.cloudBackupWhenOpen,
          style: EncoreText.sans(
            size: TextSize.footnote,
            color: EncoreColors.textTertiary,
          ),
        ),
      ),
    ];
    final audio = (audioBytes ?? 0) > 0
        ? '${l10n.cloudBackupAudio} · ${_size(context, audioBytes)}'
        : l10n.cloudBackupAudio;
    final what = [
      SettingsGroup(
        title: l10n.cloudBackupInclude,
        rows: [
          SettingsRow(
            icon: TablerIcons.microphone,
            label: audio,
            toggle: backup.audio,
            onToggle: () => backup.audio = !backup.audio,
          ),
          SettingsRow(
            icon: TablerIcons.settings,
            label: l10n.backupIncludeAppSettings,
            toggle: auto.settings,
            onToggle: () => auto.settings = !auto.settings,
          ),
          SettingsRow(
            icon: TablerIcons.keyboard,
            label: l10n.backupIncludeBindings,
            toggle: auto.bindings,
            onToggle: () => auto.bindings = !auto.bindings,
          ),
        ],
      ),
      SettingsGroup(
        title: l10n.cloudBackupMore,
        rows: [
          SettingsRow(
            icon: TablerIcons.cloud_download,
            label: l10n.cloudBackupRestoreRow,
            opens: true,
            onTap: onRestore,
          ),
          _filesRow(l10n),
        ],
      ),
    ];
    if (!wide) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [...when, ...what],
      );
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final (i, side) in [when, what].indexed) ...[
          if (i > 0) const SizedBox(width: 24),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: side,
            ),
          ),
        ],
      ],
    );
  }
}
