import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../../backup/backup_actions.dart';
import '../storage_use.dart';
import 'storage_bar.dart';

/// [kind]'s row in Settings › Storage: its color, name and size ([bytes];
/// null while it's measured), opening what's in it below ([open]).
class StorageKindRow extends StatelessWidget {
  const StorageKindRow({
    required this.kind,
    required this.bytes,
    required this.open,
    required this.onTap,
    super.key,
  });

  final StorageKind kind;
  final int? bytes;
  final bool open;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return MergeSemantics(
      child: Semantics(
        button: true,
        expanded: open,
        child: Tap(
          onTap: onTap,
          radius: 14,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 46),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Row(
                children: [
                  Container(
                    width: 10,
                    height: 10,
                    decoration: BoxDecoration(
                      color: kind.color,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      kind.label(l10n),
                      style: EncoreText.sans(size: TextSize.body),
                    ),
                  ),
                  Text(
                    storageSize(l10n, bytes),
                    style: EncoreText.sans(
                      size: TextSize.callout,
                      color: EncoreColors.textMuted,
                    ),
                  ),
                  const SizedBox(width: 8),
                  AppIcon(
                    open ? TablerIcons.chevron_down : TablerIcons.chevron_right,
                    size: 11,
                    color: EncoreColors.iconFaint,
                    directional: !open,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// [bytes] written out, or "…" while they're being measured.
String storageSize(AppLocalizations l10n, int? bytes) =>
    bytes == null ? backupSizePending : formatBytes(bytes, l10n.localeName);

/// A line of text under an open kind.
class StorageNote extends StatelessWidget {
  const StorageNote(this.text, {this.strong = false, super.key});

  final String text;
  final bool strong;

  @override
  Widget build(BuildContext context) => Text(
    text,
    style: EncoreText.sans(
      size: TextSize.callout,
      color: strong ? EncoreColors.textPrimary : EncoreColors.textTertiary,
    ),
  );
}

/// A button under an open kind.
class StorageButton extends StatelessWidget {
  const StorageButton({required this.label, required this.onTap, super.key});

  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => SoftButton(
    label: label,
    height: 40,
    radius: 10,
    fontSize: TextSize.callout,
    horizontal: 14,
    onTap: onTap,
  );
}

/// One score or track under an open kind: its [name], [bytes], and a
/// button that removes it ([action] says how).
class StorageItemRow extends StatelessWidget {
  const StorageItemRow({
    required this.name,
    required this.bytes,
    required this.action,
    required this.onRemove,
    super.key,
  });

  final String name;
  final int bytes;
  final String action;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: const BoxConstraints(minHeight: 44),
    child: Row(
      children: [
        Expanded(
          child: Text(
            name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: EncoreText.sans(size: TextSize.callout),
          ),
        ),
        const SizedBox(width: 8),
        Text(
          storageSize(context.l10n, bytes),
          style: EncoreText.sans(
            size: TextSize.callout,
            color: EncoreColors.textMuted,
          ),
        ),
        const SizedBox(width: 8),
        RoundIconButton(
          icon: TablerIcons.trash,
          tooltip: action,
          size: 32,
          iconSize: 14,
          background: Colors.transparent,
          foreground: onRemove == null
              ? EncoreColors.disabledText
              : EncoreColors.textSecondary,
          onTap: onRemove,
        ),
      ],
    ),
  );
}
