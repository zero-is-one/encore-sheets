import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';

/// The score details' properties menu, beside its close button (a circled
/// chevron): what can be done with the score as a whole. For now, New tab
/// opens it in a reader tab of its own.
class DetailsPropertiesMenu extends StatelessWidget {
  const DetailsPropertiesMenu({required this.onNewTab, super.key});

  final VoidCallback onNewTab;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return PopupMenuButton<VoidCallback>(
      tooltip: l10n.detailsPropertiesMenu,
      color: EncoreColors.ink,
      position: PopupMenuPosition.under,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: EncoreColors.white(0.1)),
      ),
      onSelected: (run) => run(),
      itemBuilder: (_) => [
        PopupMenuItem(
          value: onNewTab,
          height: 40,
          child: Row(
            spacing: 12,
            children: [
              AppIcon(
                TablerIcons.browser_plus,
                size: 15,
                color: EncoreColors.white(0.8),
              ),
              Text(l10n.tabsNew, style: EncoreText.sans(size: 13.5)),
            ],
          ),
        ),
      ],
      child: SizedBox.square(
        dimension: 36,
        child: Center(
          child: AppIcon(
            TablerIcons.circle_chevron_down,
            size: 20,
            color: EncoreColors.white(0.75),
          ),
        ),
      ),
    );
  }
}
