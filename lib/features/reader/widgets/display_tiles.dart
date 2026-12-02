import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../reader_models.dart';
import 'display_choices.dart';

/// The Display card's View choice: Pages, Two pages, Scroll or Reflow, one
/// at a time, as picture tiles.
class DisplayViewTiles extends StatelessWidget {
  const DisplayViewTiles({
    required this.options,
    required this.onChanged,
    this.status,
    this.action,
    super.key,
  });

  final DisplayOptions options;
  final VoidCallback onChanged;

  /// On a score's own card ([DisplayGroup.status], [DisplayGroup.action]).
  final Widget? status;
  final Widget? action;

  static const _shapes = {
    ViewMode.pages: PageShape.single,
    ViewMode.twoUp: PageShape.twoUp,
    ViewMode.scroll: PageShape.scroll,
    ViewMode.reflow: PageShape.reflow,
  };

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final view = options.view;
    return DisplayGroup(
      label: l10n.displayView,
      status: status,
      action: action,
      child: DisplayChoices(
        children: [
          for (final m in ViewMode.values)
            DisplayChoice(
              diagram: _shapes[m],
              label: m.label(l10n),
              on: view == m,
              onTap: () {
                options.view = m;
                onChanged();
              },
            ),
        ],
      ),
    );
  }
}
