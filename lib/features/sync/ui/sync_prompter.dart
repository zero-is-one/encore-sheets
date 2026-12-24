import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../run/sync_session.dart';
import 'sync_texts.dart';

/// Asks the user to confirm warnings during a sync, with dialogs.
/// [onAsking] hears what's on screen (a device host tells the joining
/// device).
class DialogPrompter implements SyncPrompter {
  DialogPrompter(this.context, {required this.other, this.onAsking});

  final BuildContext context;

  /// The other side's name.
  final String other;
  final void Function(String? title)? onAsking;

  @override
  Future<bool> confirm(SyncWarning w) async {
    final l10n = context.l10n;
    onAsking?.call(l10n.syncWarnTitle);
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: EncoreColors.ink,
        title: Text(
          l10n.syncWarnTitle,
          style: EncoreText.serif(size: TextSize.headline),
        ),
        content: Text(
          l10n.warningText(w, other),
          style: EncoreText.sans(
            size: TextSize.body,
            color: EncoreColors.textSecondary,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.commonCancel),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(
              l10n.syncContinue,
              style: const TextStyle(color: EncoreColors.amber),
            ),
          ),
        ],
      ),
    );
    onAsking?.call(null);
    return ok ?? false;
  }
}
