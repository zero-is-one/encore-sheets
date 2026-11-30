import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../library_view.dart';

/// Sort dropdown: a 40px box (library heading) or, with [chip], a chip
/// sized like the filter chips with a sort icon in front.
class SortMenu extends StatelessWidget {
  const SortMenu({
    required this.sort,
    required this.onSort,
    this.chip = false,
    super.key,
  });

  final ScoreSort sort;
  final ValueChanged<ScoreSort> onSort;
  final bool chip;

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<ScoreSort>(
      initialValue: sort,
      onSelected: onSort,
      color: EncoreColors.ink,
      position: PopupMenuPosition.under,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: EncoreColors.white(0.1)),
      ),
      itemBuilder: (_) => [
        for (final s in ScoreSort.values)
          PopupMenuItem(
            value: s,
            child: Text(s.label, style: EncoreText.sans(size: 13)),
          ),
      ],
      child: Container(
        height: chip ? 36 : 40,
        padding: EdgeInsets.only(left: 14, right: chip ? 14 : 12),
        decoration: BoxDecoration(
          color: EncoreColors.white(chip ? 0.04 : 0.07),
          borderRadius: BorderRadius.circular(chip ? 18 : 12),
          border: Border.all(color: EncoreColors.white(0.1)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (chip) ...[
              Fa(
                FontAwesomeIcons.arrowDownWideShort,
                size: 11,
                color: EncoreColors.white(0.6),
              ),
              const SizedBox(width: 8),
            ],
            Text(
              sort.label,
              style: chip
                  ? EncoreText.sans(
                      size: 12.5,
                      weight: FontWeight.w500,
                      color: EncoreColors.white(0.85),
                    )
                  : EncoreText.sans(size: 13),
            ),
            SizedBox(width: chip ? 8 : 12),
            Fa(
              FontAwesomeIcons.chevronDown,
              size: chip ? 9 : 10,
              color: EncoreColors.white(0.45),
            ),
          ],
        ),
      ),
    );
  }
}

/// Segmented toggle between the given score [layouts].
class LayoutToggle extends StatelessWidget {
  const LayoutToggle({
    required this.layout,
    required this.layouts,
    required this.onLayout,
    super.key,
  });

  final ScoreLayout layout;
  final List<ScoreLayout> layouts;
  final ValueChanged<ScoreLayout> onLayout;

  @override
  Widget build(BuildContext context) {
    Widget button(ScoreLayout value, FaIconData icon) {
      final on = layout == value;
      return SizedBox(
        width: 36,
        height: 32,
        child: Tap(
          onTap: () => onLayout(value),
          radius: 8,
          color: on ? Colors.white : Colors.transparent,
          child: Center(
            child: Fa(
              icon,
              size: 13,
              color: on ? EncoreColors.ink : EncoreColors.white(0.6),
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: EncoreColors.white(0.07),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: EncoreColors.white(0.1)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final l in layouts)
            button(l, switch (l) {
              ScoreLayout.grid => FontAwesomeIcons.grip,
              ScoreLayout.list => FontAwesomeIcons.list,
              ScoreLayout.compact => FontAwesomeIcons.bars,
            }),
        ],
      ),
    );
  }
}
