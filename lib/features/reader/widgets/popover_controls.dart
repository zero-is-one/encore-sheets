import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../../library/widgets/score_tile_parts.dart';

/// Full-width search field under the heading of the reader's Scores and
/// Setlists popovers.
class PopoverSearchField extends StatelessWidget {
  const PopoverSearchField({
    required this.hint,
    required this.onSearch,
    super.key,
  });

  final String hint;
  final ValueChanged<String> onSearch;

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
          Fa(
            FontAwesomeIcons.magnifyingGlass,
            size: 13,
            color: EncoreColors.white(0.45),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: TextField(
              onChanged: (q) => onSearch(q.trim()),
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

/// Amber create button at the top right of those popovers ("Import",
/// "New setlist"). [onTap] gets the button's screen rect, to anchor a menu.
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
    return AmberButton(
      icon: FontAwesomeIcons.plus,
      label: label,
      height: 40,
      radius: 12,
      fontSize: 13,
      horizontal: 14,
      onTap: () => onTap(rectOf(context)),
    );
  }
}
