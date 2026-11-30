import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../../library/widgets/score_tile_parts.dart';

/// Search field + amber create button, shown under the heading of the
/// reader's Scores and Setlists popovers. [onCreate] gets the button's
/// screen rect, to anchor a menu under it.
class PopoverSearchRow extends StatelessWidget {
  const PopoverSearchRow({
    required this.hint,
    required this.createLabel,
    required this.onSearch,
    required this.onCreate,
    super.key,
  });

  final String hint;
  final String createLabel;
  final ValueChanged<String> onSearch;
  final ValueChanged<Rect> onCreate;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Container(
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
          ),
        ),
        const SizedBox(width: 8),
        Builder(
          builder: (context) => AmberButton(
            icon: FontAwesomeIcons.plus,
            label: createLabel,
            height: 40,
            radius: 12,
            fontSize: 13,
            horizontal: 14,
            onTap: () => onCreate(rectOf(context)),
          ),
        ),
      ],
    );
  }
}
