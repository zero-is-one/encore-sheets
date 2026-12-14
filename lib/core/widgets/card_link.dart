import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/encore_colors.dart';
import '../theme/encore_theme.dart';
import 'encore_widgets.dart';

/// A line pointing to another card ("To replace the whole library
/// instead, use Backup › Restore"): a link that opens it when [onTap] is
/// given, plain text otherwise.
class CardLink extends StatelessWidget {
  const CardLink({required this.text, this.onTap, super.key});

  final String text;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final style = EncoreText.sans(
      size: TextSize.footnote,
      color: onTap == null ? EncoreColors.textMuted : EncoreColors.amber,
    );
    final line = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
      child: Row(
        children: [
          Expanded(child: Text(text, style: style)),
          if (onTap != null) ...[
            const SizedBox(width: 6),
            const AppIcon(
              TablerIcons.arrow_right,
              size: 14,
              color: EncoreColors.amber,
            ),
          ],
        ],
      ),
    );
    if (onTap == null) return line;
    return Semantics(
      link: true,
      child: Tap(onTap: onTap, radius: 8, child: line),
    );
  }
}
