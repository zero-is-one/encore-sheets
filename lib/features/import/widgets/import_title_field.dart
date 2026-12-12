import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';

/// The Import Settings title row: an editable title in [controller], with
/// a button that clears it.
class ImportTitleField extends StatelessWidget {
  const ImportTitleField({
    required this.controller,
    required this.onChanged,
    super.key,
  });

  final TextEditingController controller;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Padding(
      padding: const EdgeInsetsDirectional.only(start: 14, end: 4),
      child: SizedBox(
        height: 46,
        child: Row(
          spacing: 12,
          children: [
            SizedBox(
              width: 22,
              child: AppIcon(
                TablerIcons.typography,
                size: 15,
                color: EncoreColors.textPrimary,
              ),
            ),
            Text(
              l10n.importOptionsTitleField,
              style: EncoreText.sans(
                size: TextSize.body,
                color: EncoreColors.textTertiary,
              ),
            ),
            Expanded(
              child: TextField(
                controller: controller,
                autocorrect: false,
                onChanged: onChanged,
                cursorColor: EncoreColors.amber,
                style: EncoreText.sans(size: TextSize.body),
                decoration: const InputDecoration.collapsed(hintText: ''),
              ),
            ),
            ListenableBuilder(
              listenable: controller,
              builder: (context, _) => controller.text.isEmpty
                  ? const SizedBox(width: 38)
                  : Tooltip(
                      message: l10n.importOptionsClearTitle,
                      child: Tap(
                        onTap: () {
                          controller.clear();
                          onChanged('');
                        },
                        radius: 999,
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: AppIcon(
                            TablerIcons.x,
                            size: 14,
                            color: EncoreColors.textTertiary,
                          ),
                        ),
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
