import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/encore_colors.dart';
import '../../../../core/theme/encore_theme.dart';

/// Asks for a text annotation (or, with [title], [action] and [hint], any
/// short text: a stamp's name); null when cancelled.
Future<String?> askInkText(
  BuildContext context, {
  String initial = '',
  String title = 'Add text',
  String action = 'Add',
  String hint = 'lighter LH, breathe…',
}) {
  final text = TextEditingController(text: initial);
  return showDialog<String>(
    context: context,
    builder: (context) => AlertDialog(
      backgroundColor: EncoreColors.ink,
      title: Text(title, style: EncoreText.serif(size: 22)),
      content: TextField(
        controller: text,
        autofocus: true,
        maxLines: 3,
        minLines: 1,
        style: EncoreText.sans(size: 15),
        cursorColor: EncoreColors.amber,
        decoration: InputDecoration(hintText: hint),
        onSubmitted: (v) => Navigator.of(context).pop(v),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text('Cancel', style: EncoreText.sans(size: 14)),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(text.text),
          child: Text(
            action,
            style: EncoreText.sans(size: 14, color: EncoreColors.amber),
          ),
        ),
      ],
    ),
  );
}
