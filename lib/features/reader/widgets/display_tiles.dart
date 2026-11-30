import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../reader_models.dart';
import 'display_choices.dart';

/// The Display card's page-turn toggles: Half page and Reflow, as tiles
/// that light up amber when on. Below them, a hint or link for whichever
/// needs one.
class DisplayQuickTiles extends StatelessWidget {
  const DisplayQuickTiles({
    required this.options,
    required this.onChanged,
    required this.onEditZones,
    super.key,
  });

  final DisplayOptions options;
  final VoidCallback onChanged;

  /// Opens the reflow zone editor.
  final VoidCallback onEditZones;

  void _set(VoidCallback change) {
    change();
    onChanged();
  }

  @override
  Widget build(BuildContext context) {
    final o = options;
    return DisplayGroup(
      label: 'PAGE TURNS',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          DisplayChoices(
            children: [
              DisplayChoice(
                icon: TablerIcons.separator_horizontal,
                label: 'Half page',
                on: o.halfPage,
                onTap: () => _set(() => o.halfPage = !o.halfPage),
              ),
              DisplayChoice(
                icon: TablerIcons.align_justified,
                label: 'Reflow',
                on: o.reflow,
                onTap: () => _set(() => o.reflow = !o.reflow),
              ),
            ],
          ),
          if (o.halfPage)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                'Drag the amber tab on the page to set where it splits.',
                style: EncoreText.sans(
                  size: 11.5,
                  color: EncoreColors.white(0.45),
                ),
              ),
            ),
          if (o.reflow)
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
