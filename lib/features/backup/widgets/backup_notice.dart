import 'dart:async';

import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/library/library.dart';
import '../../../core/storage/app_storage.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../../import/cloud/cloud_accounts.dart';
import '../places/backup_places.dart';
import '../places/library_restore.dart';
import 'backup_hero.dart';
import 'inline_confirm.dart';

/// What backup has to say over the score: how far a restore's downloads
/// are, or, once, that the library is only on this device. Nothing
/// otherwise. The reader leaves it out while the music is being played or
/// something else is open.
class BackupNotice extends StatelessWidget {
  const BackupNotice({required this.onSetUp, super.key});

  /// Opens Backup.
  final VoidCallback onSetUp;

  /// The library asks to be backed up once it has more scores than this.
  static const fewScores = 3;

  /// Whether to ask now. Not where the library isn't saved at all.
  static bool get _asks =>
      !BackupPlaces.shared.prompted &&
      !BackupPlaces.shared.places.any((p) => p.away) &&
      AppStorage.root != null &&
      Library.shared.scores.length > fewScores;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([
      BackupPlaces.shared,
      LibraryRestore.shared,
      CloudAccounts.shared,
    ]),
    builder: (context, _) {
      final card =
          LibraryRestore.shared.active || LibraryRestore.shared.incomplete
          ? _restoring(context)
          : _asks
          ? _ask(context)
          : null;
      if (card == null) return const SizedBox.shrink();
      return ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 440),
        child: FrostedPanel(
          radius: 18,
          padding: const EdgeInsets.all(16),
          child: card,
        ),
      );
    },
  );

  Widget _ask(BuildContext context) {
    final l10n = context.l10n;
    final backup = BackupPlaces.shared;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Line(
          icon: TablerIcons.cloud_upload,
          title: l10n.cloudPromptTitle(Library.shared.scores.length),
          body: l10n.cloudPromptBody,
        ),
        const SizedBox(height: 14),
        Wrap(
          alignment: WrapAlignment.end,
          spacing: 8,
          runSpacing: 8,
          children: [
            SoftButton(
              label: l10n.cloudPromptLater,
              height: 44,
              radius: 12,
              onTap: backup.answerPrompt,
            ),
            AmberButton(
              label: l10n.cloudPromptSetUp,
              height: 44,
              radius: 12,
              onTap: () {
                backup.answerPrompt();
                onSetUp();
              },
            ),
          ],
        ),
      ],
    );
  }

  /// Goes on with the restore, also from an account connected since. Still
  /// signed out: Backup has Sign in again.
  Future<void> _retry(BuildContext context) async {
    final restore = LibraryRestore.shared;
    await restore.resume();
    if (context.mounted && restore.error != null && _signedOut(restore.from)) {
      onSetUp();
    }
  }

  static bool _signedOut(BackupWhere? from) =>
      from?.kind == PlaceKind.cloud &&
      (BackupPlaces.accountOf(from!)?.signedOut ?? true);

  Widget _restoring(BuildContext context) {
    final l10n = context.l10n;
    final restore = LibraryRestore.shared;
    if (restore.incomplete) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 10,
        children: [
          _Line(
            icon: TablerIcons.alert_triangle,
            title: l10n.cloudRestoreIncomplete,
            body: l10n.cloudRestoreLost,
          ),
          Text(
            l10n.cloudRestoreProgress(restore.doneFiles, restore.totalFiles),
          ),
          Text(
            restore.firstMissing,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          Wrap(
            alignment: WrapAlignment.end,
            spacing: 8,
            children: [
              SoftButton(
                label: l10n.commonClose,
                height: 40,
                radius: 12,
                onTap: restore.dismissLoss,
              ),
              SoftButton(
                label: l10n.commonRetry,
                height: 40,
                radius: 12,
                onTap: () => unawaited(restore.retryMissing()),
              ),
            ],
          ),
        ],
      );
    }
    final stopped = restore.error != null;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Line(
          icon: TablerIcons.cloud_download,
          title: l10n.cloudRestoreOngoing,
          body: stopped
              ? l10n.cloudRestoreStopped
              : l10n.cloudRestoreOngoingBody,
        ),
        const SizedBox(height: 12),
        BackupProgress(
          value: restore.progress,
          text: l10n.cloudRestoreProgress(
            restore.doneFiles,
            restore.totalFiles,
          ),
        ),
        if (stopped) _Stopped(onRetry: () => unawaited(_retry(context))),
      ],
    );
  }
}

/// What to do about a restore's downloads that stopped: try again, or give
/// up on them.
class _Stopped extends StatefulWidget {
  const _Stopped({required this.onRetry});

  final VoidCallback onRetry;

  @override
  State<_Stopped> createState() => _StoppedState();
}

class _StoppedState extends State<_Stopped> {
  bool _asking = false;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    if (_asking) {
      return Padding(
        padding: const EdgeInsets.only(top: 12),
        child: InlineConfirm(
          message: l10n.cloudRestoreGiveUpAsk,
          confirmLabel: l10n.cloudRestoreGiveUp,
          destructive: true,
          onConfirm: LibraryRestore.shared.giveUp,
          onCancel: () => setState(() => _asking = false),
        ),
      );
    }
    return Wrap(
      alignment: WrapAlignment.end,
      spacing: 8,
      runSpacing: 8,
      children: [
        SoftButton(
          label: l10n.cloudRestoreGiveUp,
          height: 40,
          radius: 12,
          onTap: () => setState(() => _asking = true),
        ),
        SoftButton(
          label: l10n.commonRetry,
          height: 40,
          radius: 12,
          onTap: widget.onRetry,
        ),
      ],
    );
  }
}

class _Line extends StatelessWidget {
  const _Line({required this.icon, required this.title, required this.body});

  final IconData icon;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    liveRegion: true,
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 12,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 1),
          child: AppIcon(
            icon,
            size: 20,
            color: icon == TablerIcons.alert_triangle
                ? EncoreColors.attention
                : EncoreColors.textSecondary,
          ),
        ),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 3,
            children: [
              Text(
                title,
                style: EncoreText.sans(
                  size: TextSize.subhead,
                  weight: FontWeight.w600,
                ),
              ),
              Text(
                body,
                style: EncoreText.sans(
                  size: TextSize.callout,
                  height: 1.4,
                  color: EncoreColors.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}
