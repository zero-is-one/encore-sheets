import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';

/// Row of icon + label segments with one selected (display options).
class ReaderSegmented extends StatelessWidget {
  const ReaderSegmented({
    required this.options,
    required this.selected,
    required this.onSelect,
    super.key,
  });

  final List<(FaIconData, String)> options;
  final int selected;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: EncoreColors.white(0.06),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        spacing: 4,
        children: [
          for (var i = 0; i < options.length; i++)
            Expanded(
              child: SizedBox(
                height: 44,
                child: Tap(
                  onTap: () => onSelect(i),
                  radius: 8,
                  color: i == selected ? Colors.white : Colors.transparent,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Fa(
                        options[i].$1,
                        size: 13,
                        color: i == selected
                            ? EncoreColors.ink
                            : EncoreColors.white(0.75),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        options[i].$2,
                        style: EncoreText.sans(
                          size: 13,
                          weight: FontWeight.w500,
                          color: i == selected
                              ? EncoreColors.ink
                              : EncoreColors.white(0.75),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
