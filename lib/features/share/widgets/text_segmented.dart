import 'package:material_ui/material_ui.dart';

import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';

/// Compact text-only segmented choice (expiry, backup kind, follow mode).
/// Like ReaderSegmented, but labels shrink to fit narrow cards.
class TextSegmented extends StatelessWidget {
  const TextSegmented({
    required this.options,
    required this.selected,
    required this.onSelect,
    this.height = 36,
    super.key,
  });

  final List<String> options;
  final int selected;
  final ValueChanged<int> onSelect;
  final double height;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: EncoreColors.fill,
        borderRadius: BorderRadius.circular(11),
      ),
      child: Row(
        spacing: 3,
        children: [
          for (final (i, label) in options.indexed)
            Expanded(
              child: SizedBox(
                height: height,
                child: Tap(
                  onTap: () => onSelect(i),
                  radius: 8,
                  color: i == selected ? Colors.white : Colors.transparent,
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          label,
                          style: EncoreText.sans(
                            size: TextSize.callout,
                            weight: FontWeight.w500,
                            color: i == selected
                                ? EncoreColors.ink
                                : EncoreColors.textSecondary,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
