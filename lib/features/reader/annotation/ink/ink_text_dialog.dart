import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/encore_colors.dart';
import '../../../../core/theme/encore_theme.dart';

/// Asks for a text annotation; null when cancelled.
Future<String?> askInkText(BuildContext context, {String initial = ''}) {
  final text = TextEditingController(text: initial);
  return showDialog<String>(
    context: context,
    builder: (context) => AlertDialog(
      backgroundColor: EncoreColors.ink,
      title: Text('Add text', style: EncoreText.serif(size: 22)),
      content: TextField(
        controller: text,
        autofocus: true,
        maxLines: 3,
        minLines: 1,
        style: EncoreText.sans(size: 15),
        cursorColor: EncoreColors.amber,
        decoration: const InputDecoration(hintText: 'lighter LH, breathe…'),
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
            'Add',
            style: EncoreText.sans(size: 14, color: EncoreColors.amber),
          ),
        ),
      ],
    ),
  );
}
