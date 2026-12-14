import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_switch.dart';
import '../../../core/widgets/encore_widgets.dart';

/// Last backup line, what a backup holds, the App settings and Pedal &
/// MIDI bindings switches (for every backup, manual and automatic), and
/// the Create backup button, which turns into a progress bar while [busy].
class CreateBackupPanel extends StatelessWidget {
  const CreateBackupPanel({
    required this.lastBackup,
    required this.size,
    required this.settings,
    required this.onSettings,
    required this.bindings,
    required this.onBindings,
    required this.busy,
    required this.onCreate,
    super.key,
  });

  final String lastBackup;

  /// About how big a backup would be ("1.4 GB").
  final String size;

  final bool settings;
  final VoidCallback onSettings;
  final bool bindings;
  final VoidCallback onBindings;
  final bool busy;
  final VoidCallback onCreate;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final muted = EncoreText.sans(
      size: TextSize.footnote,
      color: EncoreColors.textMuted,
    );
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: EncoreColors.fill,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const AppIcon(
                TablerIcons.cloud_check,
                size: 15,
                color: EncoreColors.emerald,
              ),
              const SizedBox(width: 10),
              Text(l10n.backupLast, style: muted),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  lastBackup,
                  key: const ValueKey('last-backup'),
                  textAlign: TextAlign.end,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: EncoreText.sans(
                    size: TextSize.callout,
                    weight: FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            l10n.backupIntro(size),
            style: EncoreText.sans(
              size: TextSize.callout,
              color: EncoreColors.textSecondary,
            ),
          ),
          const SizedBox(height: 6),
          _PartSwitch(
            icon: TablerIcons.settings,
            label: l10n.backupIncludeAppSettings,
            value: settings,
            onTap: busy ? null : onSettings,
          ),
          _PartSwitch(
            icon: TablerIcons.keyboard,
            label: l10n.backupIncludeBindings,
            value: bindings,
            onTap: busy ? null : onBindings,
          ),
          Text(l10n.backupPartsNote, style: muted),
          const SizedBox(height: 10),
          if (busy)
            const _Progress()
          else
            AmberButton(
              label: l10n.backupCreate,
              icon: TablerIcons.archive,
              height: 44,
              radius: 12,
              fontSize: 14,
              expand: true,
              onTap: onCreate,
            ),
        ],
      ),
    );
  }
}

/// A switch row: whether a part goes in every backup.
class _PartSwitch extends StatelessWidget {
  const _PartSwitch({
    required this.icon,
    required this.label,
    required this.value,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool value;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 44,
      child: Tap(
        onTap: onTap,
        radius: 10,
        child: Row(
          children: [
            AppIcon(icon, size: 15, color: EncoreColors.textPrimary),
            const SizedBox(width: 12),
            Expanded(
              child: Text(label, style: EncoreText.sans(size: TextSize.body)),
            ),
            EncoreSwitch(value: value, onTap: onTap),
          ],
        ),
      ),
    );
  }
}

class _Progress extends StatelessWidget {
  const _Progress();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 44,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            context.l10n.backupCreating,
            style: EncoreText.sans(size: TextSize.callout),
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(3),
            child: LinearProgressIndicator(
              minHeight: 6,
              backgroundColor: EncoreColors.fillActive,
              color: EncoreColors.amber,
            ),
          ),
        ],
      ),
    );
  }
}
