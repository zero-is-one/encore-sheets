import 'package:material_ui/material_ui.dart';

import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';

/// Dark filled text field used across the setlist editor.
class EditorField extends StatelessWidget {
  const EditorField({
    required this.controller,
    this.hint,
    this.icon,
    this.onChanged,
    this.onSubmitted,
    this.focusNode,
    this.maxLines = 1,
    this.autofocus = false,
    this.style,
    super.key,
  });

  final TextEditingController controller;
  final String? hint;
  final IconData? icon;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final FocusNode? focusNode;
  final int maxLines;
  final bool autofocus;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      focusNode: focusNode,
      autofocus: autofocus,
      onChanged: onChanged,
      onSubmitted: onSubmitted,
      minLines: 1,
      maxLines: maxLines,
      cursorColor: EncoreColors.amber,
      style: style ?? EncoreText.sans(size: TextSize.callout),
      decoration: InputDecoration(
        isDense: true,
        hintText: hint,
        hintStyle: EncoreText.sans(
          size: TextSize.callout,
          color: EncoreColors.textMuted,
        ),
        filled: true,
        fillColor: EncoreColors.fill,
        prefixIcon: icon == null
            ? null
            : Padding(
                padding: const EdgeInsetsDirectional.only(start: 12, end: 8),
                child: AppIcon(icon!, size: 13, color: EncoreColors.textMuted),
              ),
        prefixIconConstraints: const BoxConstraints(minHeight: 20),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 12,
          vertical: 11,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(
            color: EncoreColors.amber.withValues(alpha: 0.6),
          ),
        ),
      ),
    );
  }
}
