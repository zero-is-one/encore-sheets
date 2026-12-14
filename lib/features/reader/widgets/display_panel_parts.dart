import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';

/// A Display card's heading: the [title] and a close button.
class DisplayPanelHeader extends StatelessWidget {
  const DisplayPanelHeader({
    required this.title,
    required this.onClose,
    super.key,
  });

  final String title;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: EncoreText.serif(size: TextSize.headline),
          ),
        ),
        RoundIconButton(
          icon: TablerIcons.x,
          tooltip: context.l10n.commonClose,
          size: 36,
          iconSize: 14,
          background: EncoreColors.fillRaised,
          onTap: onClose,
        ),
      ],
    );
  }
}
