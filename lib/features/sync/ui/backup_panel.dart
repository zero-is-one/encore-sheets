import 'dart:async';
import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/app_work.dart';
import '../../../core/l10n/l10n.dart';
import '../../../core/library/pick_files.dart';
import '../../../core/models/relative_time.dart';
import '../../../core/phone.dart';
import '../../../core/storage/backup.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/card_link.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../backup/backup_peer.dart';
import '../model/sync_options.dart';
import '../run/sync_session.dart';
import 'device_parts.dart';
import 'shores_view.dart';
import 'sync_prefs.dart';
import 'sync_prompter.dart';

/// Merge from a backup: update this device from a backup file or one of
/// its own snapshots: pick the source, then the two shores with it on the
/// right (it never changes). A line points to Backup › Restore, which
/// replaces the library instead.
class BackupPanel extends StatefulWidget {
  const BackupPanel({required this.prefs, this.onReplace, super.key});

  final SyncPrefs prefs;

  /// Opens Tools › Backup; the line pointing there is plain text when
  /// null.
  final VoidCallback? onReplace;

  static (File, String)? _next;

  /// Makes the next panel open on the backup [file], called [label]
  /// (Backup › Restore › Add to this library).
  static void openWith(File file, String label) => _next = (file, label);

  @override
  State<BackupPanel> createState() => _BackupPanelState();
}

class _BackupPanelState extends State<BackupPanel> {
  SyncSession? _session;

  /// Daily snapshots are left out: they don't hold the recordings, and
  /// merging one would lose the links to them.
  late final Future<List<Snapshot>> _snapshots = Backups.snapshots().then(
    (all) => [
      for (final s in all)
        if (s.reason != Backups.daily) s,
    ],
  );

  @override
  void initState() {
    super.initState();
    if (BackupPanel._next case (final file, final label)?) {
      BackupPanel._next = null;
      _session = _merging(file, label);
    }
  }

  static const _types = XTypeGroup(
    label: 'Encore backup',
    extensions: ['zip', 'encorebackup'],
    uniformTypeIdentifiers: ['public.zip-archive', 'public.data'],
  );

  Future<void> _pickFile() async {
    final f = await AppWork.during(() => pickFile(const [_types]));
    if (f == null) return;
    _use(File(f.path), f.name);
  }

  SyncSession _merging(File file, String label) => SyncSession(
    BackupPeer(file, label: label),
    widget.prefs.options(SyncMode.backup),
  );

  void _use(File file, String label) =>
      setState(() => _session = _merging(file, label));

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final s = _session;
    if (s != null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: PhoneScreen.sideways(context)
                ? const EdgeInsets.symmetric(horizontal: 12)
                : const EdgeInsets.fromLTRB(24, 12, 24, 0),
            child: Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: s.phase == SyncPhase.running
                    ? null
                    : () => setState(() => _session = null),
                icon: const Icon(TablerIcons.chevron_left, size: 18),
                label: Text(l10n.syncOtherSource),
              ),
            ),
          ),
          Expanded(
            child: ShoresView(
              key: ObjectKey(s),
              session: s,
              mode: SyncMode.backup,
              prefs: widget.prefs,
              otherIcon: TablerIcons.archive,
              prompter: () => DialogPrompter(context, other: s.peer.name),
            ),
          ),
        ],
      );
    }
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560),
        child: ListView(
          padding: EdgeInsets.all(PhoneScreen.either(context) ? 16 : 24),
          shrinkWrap: true,
          children: [
            SyncBox(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    l10n.syncMergeTitle,
                    style: EncoreText.serif(size: TextSize.headline),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    l10n.syncBackupIntro,
                    style: EncoreText.sans(
                      size: TextSize.body,
                      color: EncoreColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  CardLink(
                    text: l10n.syncMergeReplaceLink,
                    onTap: widget.onReplace,
                  ),
                  const SizedBox(height: 14),
                  AmberButton(
                    label: l10n.syncChooseBackup,
                    icon: TablerIcons.file_zip,
                    height: 52,
                    onTap: () => unawaited(_pickFile()),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            FutureBuilder<List<Snapshot>>(
              future: _snapshots,
              builder: (context, snap) {
                final list = snap.data ?? const [];
                if (list.isEmpty) return const SizedBox.shrink();
                return SyncBox(
                  padding: 12,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Padding(
                        padding: const EdgeInsets.all(8),
                        child: Text(
                          l10n.syncSnapshotsHeader,
                          style: EncoreText.label(
                            color: EncoreColors.textTertiary,
                          ),
                        ),
                      ),
                      for (final s in list)
                        ListTile(
                          leading: const Icon(TablerIcons.history),
                          title: Text(
                            s.reason,
                            style: EncoreText.sans(size: TextSize.subhead),
                          ),
                          subtitle: Text(
                            l10n.syncSnapshotLine(
                              relativeTime(l10n, s.taken),
                              s.scores,
                            ),
                            style: EncoreText.sans(
                              size: TextSize.footnote,
                              color: EncoreColors.textTertiary,
                            ),
                          ),
                          onTap: () => _use(
                            s.file,
                            l10n.syncSnapshotName(relativeTime(l10n, s.taken)),
                          ),
                        ),
                    ],
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
