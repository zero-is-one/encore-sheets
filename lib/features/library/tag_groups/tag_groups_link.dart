import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';

/// A quiet link that opens the tag groups ("Edit tag groups…"): under the
/// Filters sections, and beside the Tags label in Metadata.
class TagGroupsLink extends StatelessWidget {
  const TagGroupsLink({required this.label, required this.onTap, super.key});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Tap(
    onTap: onTap,
    radius: 8,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 6,
        children: [
          AppIcon(TablerIcons.tags, size: 13, color: EncoreColors.white(0.5)),
          Text(
            label,
            style: EncoreText.sans(size: 12, color: EncoreColors.white(0.6)),
          ),
        ],
      ),
    ),
  );
}
