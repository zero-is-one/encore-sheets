import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../model/sync_options.dart';
import 'sync_texts.dart';

/// "When both changed: …": the merge rule, as a button opening the
/// choices. Its label shortens to fit, so it wraps well on small screens.
class RulePicker extends StatelessWidget {
  const RulePicker({
    required this.value,
    required this.mode,
    required this.onChanged,
    super.key,
  });

  final MergeRule value;
  final SyncMode mode;
  final ValueChanged<MergeRule> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return PopupMenuButton<MergeRule>(
      tooltip: l10n.syncWhenBothChanged,
      color: EncoreColors.ink,
      initialValue: value,
      onSelected: onChanged,
      itemBuilder: (context) => [
        for (final r in MergeRule.values)
          if (!(mode == SyncMode.backup && r == MergeRule.alwaysThis) ||
              r == value)
            PopupMenuItem(
              value: r,
              child: Text(
                l10n.ruleName(r, mode),
                style: EncoreText.sans(size: TextSize.body),
              ),
            ),
      ],
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48, maxWidth: 420),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            color: EncoreColors.ink,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: EncoreColors.border),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: '${l10n.syncWhenBothChanged}: ',
                        style: EncoreText.sans(
                          size: TextSize.callout,
                          color: EncoreColors.textTertiary,
                        ),
                      ),
                      TextSpan(
                        text: l10n.ruleName(value, mode),
                        style: EncoreText.sans(
                          size: TextSize.body,
                          weight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 6),
              const Icon(TablerIcons.chevron_down, size: 16),
            ],
          ),
        ),
      ),
    );
  }
}

/// Asks before cancelling a running sync.
Future<bool> confirmCancelSync(BuildContext context) async {
  final l10n = context.l10n;
  final ok = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      backgroundColor: EncoreColors.ink,
      title: Text(
        l10n.syncCancelTitle,
        style: EncoreText.serif(size: TextSize.headline),
      ),
      content: Text(
        l10n.syncCancelBody,
        style: EncoreText.sans(
          size: TextSize.body,
          color: EncoreColors.textSecondary,
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: Text(l10n.syncKeepSyncing),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(true),
          child: Text(
            l10n.syncStopSync,
            style: const TextStyle(color: EncoreColors.rose),
          ),
        ),
      ],
    ),
  );
  return ok ?? false;
}
