import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../../../core/widgets/open_pill.dart';
import 'filters/filter_header_controls.dart';

/// Full-width search field under the heading of the reader's Scores and
/// Setlists popovers.
class PopoverSearchField extends StatelessWidget {
  const PopoverSearchField({
    required this.hint,
    required this.onSearch,
    this.autofocus = false,
    this.onSubmitted,
    super.key,
  });

  final String hint;
  final ValueChanged<String> onSearch;
  final bool autofocus;

  /// Enter in the field.
  final VoidCallback? onSubmitted;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 40,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(
        color: EncoreColors.white(0.07),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: EncoreColors.white(0.1)),
      ),
      child: Row(
        children: [
          AppIcon(
            TablerIcons.search,
            size: 13,
            color: EncoreColors.white(0.45),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: TextField(
              autofocus: autofocus,
              onChanged: (q) => onSearch(q.trim()),
              onSubmitted: switch (onSubmitted) {
                final submit? => (_) => submit(),
                null => null,
              },
              cursorColor: EncoreColors.amber,
              style: EncoreText.sans(size: 14, color: Colors.white),
              decoration: InputDecoration.collapsed(
                hintText: hint,
                hintStyle: EncoreText.sans(
                  size: 14,
                  color: EncoreColors.white(0.35),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Amber + icon at the top right of those popovers ("New setlist"), [label]
/// as its tooltip. [onTap] gets its screen rect, to anchor a menu.
class PopoverCreateButton extends StatelessWidget {
  const PopoverCreateButton({
    required this.label,
    required this.onTap,
    super.key,
  });

  final String label;
  final ValueChanged<Rect> onTap;

  @override
  Widget build(BuildContext context) {
    return HeaderIconButton(
      icon: TablerIcons.plus,
      tooltip: label,
      color: EncoreColors.amber,
      onTap: () => onTap(rectOf(context)),
    );
  }
}
