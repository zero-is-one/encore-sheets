import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../compact_setlists.dart';

/// Turns compact view on and off, beside Sort over the running order;
/// amber while it's on.
class CompactViewButton extends StatelessWidget {
  const CompactViewButton({super.key});

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: compactSetlists,
    builder: (context, on, _) => SizedBox(
      width: 44,
      height: 36,
      child: Tap(
        onTap: () => compactSetlists.value = !on,
        tooltip: context.l10n.setlistCompactView,
        selected: on,
        radius: 11,
        color: on
            ? EncoreColors.amber.withValues(alpha: 0.16)
            : EncoreColors.fill,
        border: Border.all(color: on ? EncoreColors.amber : Colors.transparent),
        child: Center(
          child: AppIcon(
            TablerIcons.baseline_density_small,
            size: 16,
            color: on ? EncoreColors.amber : EncoreColors.textPrimary,
          ),
        ),
      ),
    ),
  );
}
