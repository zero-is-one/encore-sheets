import 'package:material_ui/material_ui.dart';

import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../reader_models.dart';
import 'display_choices.dart';

/// The Display card's View choice: Pages, Two pages, Scroll, Half page or
/// Reflow, one at a time, as picture tiles. Below them, a hint or link for
/// the view that needs one.
class DisplayViewTiles extends StatelessWidget {
  const DisplayViewTiles({
    required this.options,
    required this.onChanged,
    required this.onEditZones,
    super.key,
  });

  final DisplayOptions options;
  final VoidCallback onChanged;

  /// Opens the reflow zone editor.
  final VoidCallback onEditZones;

  static const _shapes = {
    ViewMode.pages: PageShape.single,
    ViewMode.twoUp: PageShape.twoUp,
    ViewMode.scroll: PageShape.scroll,
    ViewMode.halfPage: PageShape.halfPage,
    ViewMode.reflow: PageShape.reflow,
  };

  static const _hints = {
    ViewMode.twoUp: 'Two pages side by side in landscape.',
    ViewMode.halfPage:
        'Drag the amber tab on the page to set where it splits.',
  };

  @override
  Widget build(BuildContext context) {
    final view = options.view;
    final hint = _hints[view];
    return DisplayGroup(
      label: 'VIEW',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          DisplayChoices(
            children: [
              for (final m in ViewMode.values)
                DisplayChoice(
                  diagram: _shapes[m],
                  label: m.label,
                  on: view == m,
                  onTap: () {
                    options.view = m;
                    onChanged();
                  },
                ),
            ],
          ),
          if (hint != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                hint,
                style: EncoreText.sans(
                  size: 11.5,
                  color: EncoreColors.white(0.45),
                ),
              ),
            ),
          if (view == ViewMode.reflow)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                onPressed: onEditZones,
                child: Text(
                  'Edit zones…',
                  style: EncoreText.sans(size: 13, color: EncoreColors.amber),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
