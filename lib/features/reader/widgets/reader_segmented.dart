import 'package:material_ui/material_ui.dart';

import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';

/// Row of label segments, each with an optional icon, with one selected
/// (display options, settings pages).
class ReaderSegmented extends StatelessWidget {
  const ReaderSegmented({
    required this.options,
    required this.selected,
    required this.onSelect,
    this.height = 44,
    super.key,
  });

  final List<(IconData?, String)> options;
  final double height;
  final int selected;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: EncoreColors.fill,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        spacing: 4,
        children: [
          for (var i = 0; i < options.length; i++)
            Expanded(
              child: SizedBox(
                height: height,
                child: Tap(
                  onTap: () => onSelect(i),
                  radius: 8,
                  color: i == selected ? Colors.white : Colors.transparent,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      if (options[i].$1 case final icon?) ...[
                        AppIcon(
                          icon,
                          size: 13,
                          color: i == selected
                              ? EncoreColors.ink
                              : EncoreColors.textSecondary,
                        ),
                        const SizedBox(width: 8),
                      ],
                      Flexible(
                        child: Text(
                          options[i].$2,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: EncoreText.sans(
                            size: TextSize.callout,
                            weight: FontWeight.w500,
                            color: i == selected
                                ? EncoreColors.ink
                                : EncoreColors.textSecondary,
                          ),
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
