import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/friendly_error.dart';
import '../../../core/l10n/l10n.dart';
import '../../../core/storage/auto_backup.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../../reader/settings/settings_rows.dart';
import '../../share/widgets/text_segmented.dart';
import '../backup_actions.dart';

/// Automatic backups: the switch, then how often, how many to keep and
/// where they go, and a line on when the next one is due and how much
/// space the kept ones take.
class AutoBackupGroup extends StatelessWidget {
  const AutoBackupGroup({
    required this.auto,
    required this.backupBytes,
    required this.folder,
    this.onChooseFolder,
    super.key,
  });

  final AutoBackup auto;

  /// About how big one backup is (null: still being measured).
  final int? backupBytes;

  /// The backups folder, as shown ("Documents › Encore Backups").
  final String folder;

  /// Picks another folder; null where the folder is fixed.
  final VoidCallback? onChooseFolder;

  String _note(AppLocalizations l10n) {
    if (auto.running) return l10n.backupAutoRunning;
    if (auto.error case final e?) {
      return l10n.backupAutoFailed(friendlyError(l10n, e));
    }
    final next = auto.nextDue ?? DateTime.now();
    final bytes = backupBytes;
    final size = bytes == null
        ? backupSizePending
        : formatBytes(bytes * auto.keep, l10n.localeName);
    return '${l10n.backupAutoNext(DateFormat.MMMEd(l10n.localeName).format(next))} '
        '${l10n.backupAutoKeeps(auto.keep, size)}';
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final label = EncoreText.sans(size: TextSize.body);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SettingsGroup(
          title: l10n.backupAutoHeader,
          rows: [
            SettingsRow(
              icon: TablerIcons.clock,
              label: l10n.backupAutoToggle,
              toggle: auto.on,
              onToggle: () => auto.on = !auto.on,
            ),
            if (auto.on) ...[
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(l10n.backupEvery, style: label),
                    const SizedBox(height: 8),
                    TextSegmented(
                      options: [
                        l10n.backupEveryDay,
                        l10n.backupEveryWeek,
                        l10n.backupEveryMonth,
                      ],
                      selected: auto.every.index,
                      onSelect: (i) => auto.every = BackupEvery.values[i],
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 8,
                ),
                child: Row(
                  children: [
                    Expanded(child: Text(l10n.backupKeep, style: label)),
                    _Step(
                      icon: TablerIcons.minus,
                      label: l10n.backupKeepFewer,
                      onTap: auto.keep > 1 ? () => auto.keep-- : null,
                    ),
                    SizedBox(
                      width: 84,
                      child: Text(
                        l10n.backupKeepCount(auto.keep),
                        key: const ValueKey('keep-count'),
                        textAlign: TextAlign.center,
                        style: EncoreText.sans(
                          size: TextSize.body,
                          weight: FontWeight.w500,
                        ),
                      ),
                    ),
                    _Step(
                      icon: TablerIcons.plus,
                      label: l10n.backupKeepMore,
                      onTap: auto.keep < AutoBackup.maxKeep
                          ? () => auto.keep++
                          : null,
                    ),
                  ],
                ),
              ),
              SizedBox(
                height: 46,
                child: Tap(
                  onTap: onChooseFolder,
                  radius: 14,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    child: Row(
                      children: [
                        SizedBox(
                          width: 22,
                          child: AppIcon(
                            TablerIcons.folder,
                            size: 15,
                            color: EncoreColors.textPrimary,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Text(l10n.backupSaveTo, style: label),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            folder,
                            textAlign: TextAlign.end,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: EncoreText.sans(
                              size: TextSize.callout,
                              color: EncoreColors.textTertiary,
                            ),
                          ),
                        ),
                        if (onChooseFolder != null) ...[
                          const SizedBox(width: 6),
                          AppIcon(
                            TablerIcons.chevron_right,
                            size: 11,
                            color: EncoreColors.iconFaint,
                            directional: true,
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
        if (auto.on)
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 8, 4, 0),
            child: Text(
              _note(l10n),
              key: const ValueKey('auto-note'),
              style: EncoreText.sans(
                size: TextSize.footnote,
                color: auto.error != null
                    ? EncoreColors.rose
                    : EncoreColors.textTertiary,
              ),
            ),
          ),
      ],
    );
  }
}

/// A − or + button by Keep; dimmed when [onTap] is null.
class _Step extends StatelessWidget {
  const _Step({required this.icon, required this.label, this.onTap});

  final IconData icon;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      child: Opacity(
        opacity: onTap == null ? 0.35 : 1,
        child: SizedBox(
          width: 44,
          height: 36,
          child: Tap(
            onTap: onTap,
            radius: 10,
            color: EncoreColors.fillRaised,
            child: Center(child: AppIcon(icon, size: 14)),
          ),
        ),
      ),
    );
  }
}
