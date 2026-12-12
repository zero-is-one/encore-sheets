import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';

/// Asks for a page number (1 and up); null when cancelled.
Future<int?> askPageNumber(BuildContext context) {
  final text = TextEditingController();
  int? read() {
    final n = int.tryParse(text.text.trim());
    return n == null || n < 1 ? null : n;
  }

  return showDialog<int>(
    context: context,
    builder: (context) {
      final l10n = context.l10n;
      return AlertDialog(
        backgroundColor: EncoreColors.ink,
        title: Text(
          l10n.ensembleRemoteGoToPage,
          style: EncoreText.serif(size: TextSize.headline),
        ),
        content: TextField(
          controller: text,
          autofocus: true,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          style: EncoreText.sans(size: TextSize.title),
          cursorColor: EncoreColors.amber,
          decoration: InputDecoration(hintText: l10n.ensembleRemotePageHint),
          onSubmitted: (_) => Navigator.of(context).pop(read()),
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
            onPressed: () => Navigator.of(context).pop(read()),
            child: Text(
              l10n.ensembleRemoteGo,
              style: EncoreText.sans(
                size: TextSize.body,
                color: EncoreColors.amber,
              ),
            ),
          ),
        ],
      );
    },
  ).whenComplete(text.dispose);
}
