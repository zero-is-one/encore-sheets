import 'package:material_ui/material_ui.dart';

import '../l10n/l10n.dart';
import '../theme/encore_colors.dart';
import '../theme/encore_theme.dart';

/// Asks [title] with Cancel (or [cancel]) and [action] (in red), for a
/// step that can't be undone ("Delete library?", "Revoke Claude?"). True
/// once confirmed.
Future<bool> confirmDestructive(
  BuildContext context, {
  required String title,
  required String body,
  required String action,
  String? cancel,
}) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      backgroundColor: EncoreColors.ink,
      title: Text(title, style: EncoreText.serif(size: TextSize.headline)),
      content: Text(
        body,
        style: EncoreText.sans(
          size: TextSize.body,
          color: EncoreColors.textSecondary,
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: Text(
            cancel ?? context.l10n.commonCancel,
            style: EncoreText.sans(size: TextSize.body),
          ),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(true),
          child: Text(
            action,
            style: EncoreText.sans(
              size: TextSize.body,
              color: EncoreColors.rose,
            ),
          ),
        ),
      ],
    ),
  );
  return ok ?? false;
}
