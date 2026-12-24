import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';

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
