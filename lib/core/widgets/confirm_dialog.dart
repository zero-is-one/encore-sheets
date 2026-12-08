import 'package:material_ui/material_ui.dart';

import '../l10n/l10n.dart';
import '../theme/encore_colors.dart';
import '../theme/encore_theme.dart';

/// Asks [title] with Cancel and [action] (in red), for a step that can't be
/// undone ("Delete library?", "Revoke Claude?"). True once confirmed.
Future<bool> confirmDestructive(
  BuildContext context, {
  required String title,
  required String body,
  required String action,
}) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      backgroundColor: EncoreColors.ink,
      title: Text(title, style: EncoreText.serif(size: 22)),
      content: Text(
        body,
        style: EncoreText.sans(size: 14, color: EncoreColors.white(0.7)),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: Text(
            context.l10n.commonCancel,
            style: EncoreText.sans(size: 14),
          ),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(true),
          child: Text(
            action,
            style: EncoreText.sans(size: 14, color: EncoreColors.rose),
          ),
        ),
      ],
    ),
  );
  return ok ?? false;
}
