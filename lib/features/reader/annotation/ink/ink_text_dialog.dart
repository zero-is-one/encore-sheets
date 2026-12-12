import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../core/theme/encore_colors.dart';
import '../../../../core/theme/encore_theme.dart';

/// Asks for a text annotation (or, with [title], [action] and [hint], any
/// short text: a stamp's name); null when cancelled.
Future<String?> askInkText(
  BuildContext context, {
  String initial = '',
  String? title,
  String? action,
  String? hint,
}) {
  final text = TextEditingController(text: initial);
  return showDialog<String>(
    context: context,
    builder: (context) {
      final l10n = context.l10n;
      return AlertDialog(
        backgroundColor: EncoreColors.ink,
        title: Text(
          title ?? l10n.annotationTextDialogTitle,
          style: EncoreText.serif(size: TextSize.headline),
        ),
        content: TextField(
          controller: text,
          autofocus: true,
          maxLines: 3,
          minLines: 1,
          style: EncoreText.sans(size: TextSize.subhead),
          cursorColor: EncoreColors.amber,
          decoration: InputDecoration(
            hintText: hint ?? l10n.annotationTextDialogHint,
          ),
          onSubmitted: (v) => Navigator.of(context).pop(v),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(
              l10n.commonCancel,
              style: EncoreText.sans(size: TextSize.body),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(text.text),
            child: Text(
              action ?? l10n.commonAdd,
              style: EncoreText.sans(
                size: TextSize.body,
                color: EncoreColors.amber,
              ),
            ),
          ),
        ],
      );
    },
  );
}
