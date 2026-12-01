import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/l10n.dart';
import '../theme/encore_colors.dart';
import '../theme/encore_theme.dart';
import 'encore_widgets.dart';

/// Global screen rect of the widget that owns [context] (anchors menus).
Rect rectOf(BuildContext context) {
  final box = context.findRenderObject()! as RenderBox;
  return box.localToGlobal(Offset.zero) & box.size;
}

/// Amber "OPEN" pill for the score currently open in the reader ([label]
/// "LIVE" marks the setlist being played; null: "OPEN").
class OpenPill extends StatelessWidget {
  const OpenPill({this.compact = false, this.label, super.key});

  final bool compact;
  final String? label;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: compact ? 16 : 24,
      padding: EdgeInsets.symmetric(horizontal: compact ? 6 : 8),
      decoration: BoxDecoration(
        color: EncoreColors.amber,
        borderRadius: BorderRadius.circular(12),
        boxShadow: compact
            ? null
            : const [BoxShadow(color: Color(0x40000000), blurRadius: 4)],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (!compact) ...[
            const AppIcon(TablerIcons.book, size: 9, color: EncoreColors.ink),
            const SizedBox(width: 4),
          ],
          Text(
            label ?? context.l10n.coreOpenPill,
            style: EncoreText.sans(
              size: compact ? 9.5 : 10,
              weight: FontWeight.w700,
              color: EncoreColors.ink,
            ),
          ),
        ],
      ),
    );
  }
}
