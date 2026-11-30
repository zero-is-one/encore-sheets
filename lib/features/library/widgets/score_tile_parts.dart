import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';

/// Global screen rect of the widget that owns [context] (anchors menus).
Rect rectOf(BuildContext context) {
  final box = context.findRenderObject()! as RenderBox;
  return box.localToGlobal(Offset.zero) & box.size;
}

/// Amber "OPEN" pill for the score currently open in the reader ([label]
/// "LIVE" marks the setlist being played).
class OpenPill extends StatelessWidget {
  const OpenPill({this.compact = false, this.label = 'OPEN', super.key});

  final bool compact;
  final String label;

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
            const Fa(
              FontAwesomeIcons.bookOpen,
              size: 9,
              color: EncoreColors.ink,
            ),
            const SizedBox(width: 4),
          ],
          Text(
            label,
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

/// Round selection indicator (select mode).
class SelectCircle extends StatelessWidget {
  const SelectCircle({
    required this.on,
    this.size = 28,
    this.light = true,
    super.key,
  });

  final bool on;
  final double size;
  final bool light;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: on
            ? EncoreColors.amber
            : (light ? const Color(0x66000000) : Colors.transparent),
        border: Border.all(
          width: 2,
          color: on
              ? EncoreColors.amber
              : (light ? EncoreColors.white(0.8) : EncoreColors.white(0.4)),
        ),
      ),
      child: on
          ? Center(
              child: Fa(
                FontAwesomeIcons.check,
                size: size * 0.42,
                color: EncoreColors.ink,
              ),
            )
          : null,
    );
  }
}

/// Small dark pill with an amber icon on a cover ("Notes", "Recital").
class ScoreBadge extends StatelessWidget {
  const ScoreBadge({required this.icon, required this.label, super.key});

  final FaIconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 24,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      decoration: BoxDecoration(
        color: const Color(0x8C000000),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Fa(icon, size: 9, color: EncoreColors.amber),
          const SizedBox(width: 4),
          Text(
            label,
            style: EncoreText.sans(size: 10, weight: FontWeight.w500),
          ),
        ],
      ),
    );
  }
}
