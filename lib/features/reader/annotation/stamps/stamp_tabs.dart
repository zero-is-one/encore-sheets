import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/encore_colors.dart';
import '../../../../core/theme/encore_theme.dart';
import '../../../../core/widgets/encore_widgets.dart';

/// Name of the palette tab that lists stamps used lately.
const recentTab = 'Recent';

/// Name of the palette tab with the user's own stamps.
const mineTab = 'Mine';

/// The palette tab to open: the one open last (kept while the app runs),
/// or Mine after saving a stamp.
String? stampPaletteTab;

/// The stamp palette's tabs: chips that wrap onto a second row, so every
/// tab stays in view.
class StampTabs extends StatelessWidget {
  const StampTabs({
    required this.tabs,
    required this.selected,
    required this.onSelect,
    super.key,
  });

  final List<String> tabs;
  final String selected;
  final ValueChanged<String> onSelect;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 4,
    runSpacing: 4,
    children: [
      for (final t in tabs)
        Tap(
          onTap: () => onSelect(t),
          radius: 15,
          color: t == selected ? EncoreColors.amber : EncoreColors.white(0.07),
          child: Container(
            height: 30,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            alignment: Alignment.center,
            child: Text(
              t,
              style: EncoreText.sans(
                size: 12.5,
                weight: FontWeight.w600,
                color: t == selected
                    ? EncoreColors.ink
                    : EncoreColors.white(0.75),
              ),
            ),
          ),
        ),
    ],
  );
}
