import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/encore_colors.dart';
import '../../../core/widgets/encore_widgets.dart';

/// Round checkbox leading a score row in select mode: an empty ring, or an
/// amber disc with a check when [selected].
class SelectCheck extends StatelessWidget {
  const SelectCheck({required this.selected, super.key});

  final bool selected;

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 120),
      width: 22,
      height: 22,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: selected ? EncoreColors.amber : Colors.transparent,
        border: Border.all(
          color: selected ? EncoreColors.amber : EncoreColors.white(0.35),
          width: 1.5,
        ),
      ),
      child: selected
          ? const Center(
              child: AppIcon(
                TablerIcons.check,
                size: 11,
                color: EncoreColors.ink,
              ),
            )
          : null,
    );
  }
}
