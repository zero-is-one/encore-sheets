import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/encore_colors.dart';
import '../../../core/widgets/encore_widgets.dart';

/// Round checkbox leading a score row in select mode: an empty ring, or an
/// amber disc with a check when [selected] (a paler one with a dash when
/// only [partly]).
class SelectCheck extends StatelessWidget {
  const SelectCheck({required this.selected, this.partly = false, super.key});

  final bool selected;
  final bool partly;

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 120),
      width: 22,
      height: 22,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: selected
            ? EncoreColors.amber
            : partly
            ? EncoreColors.amber.withValues(alpha: 0.3)
            : Colors.transparent,
        border: Border.all(
          color: selected || partly
              ? EncoreColors.amber
              : EncoreColors.iconFaint,
          width: 1.5,
        ),
      ),
      child: selected || partly
          ? Center(
              child: AppIcon(
                selected ? TablerIcons.check : TablerIcons.minus,
                size: 11,
                color: selected ? EncoreColors.ink : EncoreColors.amber,
              ),
            )
          : null,
    );
  }
}
