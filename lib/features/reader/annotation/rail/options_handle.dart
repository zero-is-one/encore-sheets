import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/encore_colors.dart';
import '../../../../core/widgets/encore_widgets.dart';
import 'rail_prefs.dart';

/// The lit background of the tool or pen in hand: from the control behind
/// it to the rail's edge on the side its options open
/// ([RailPrefs.toPage]), where the [OptionsHandle] goes on. Brighter while
/// the options are [open]. Like the panel's, the side is on screen,
/// whatever the reading direction.
class RailHighlight extends StatelessWidget {
  const RailHighlight({
    required this.open,
    required this.radius,
    required this.child,
    super.key,
  });

  /// The rail's padding across it, which the highlight runs over.
  static const reach = 6.0;

  final bool open;
  final double radius;
  final Widget child;

  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: _HighlightPainter(
      color: EncoreColors.amber.withValues(alpha: open ? 0.38 : 0.24),
      radius: radius,
      to: RailPrefs.shared.toPage,
    ),
    child: child,
  );
}

class _HighlightPainter extends CustomPainter {
  const _HighlightPainter({
    required this.color,
    required this.radius,
    required this.to,
  });

  final Color color;
  final double radius;
  final AxisDirection to;

  @override
  void paint(Canvas canvas, Size size) {
    const reach = RailHighlight.reach;
    final box = Offset.zero & size;
    final (rect, round) = switch (to) {
      AxisDirection.left => (
        Rect.fromLTRB(-reach, 0, box.right, box.bottom),
        BorderRadius.horizontal(right: Radius.circular(radius)),
      ),
      AxisDirection.right => (
        Rect.fromLTRB(0, 0, box.right + reach, box.bottom),
        BorderRadius.horizontal(left: Radius.circular(radius)),
      ),
      AxisDirection.up => (
        Rect.fromLTRB(0, -reach, box.right, box.bottom),
        BorderRadius.vertical(bottom: Radius.circular(radius)),
      ),
      AxisDirection.down => (
        Rect.fromLTRB(0, 0, box.right, box.bottom + reach),
        BorderRadius.vertical(top: Radius.circular(radius)),
      ),
    };
    canvas.drawRRect(round.toRRect(rect), Paint()..color = color);
  }

  @override
  bool shouldRepaint(_HighlightPainter old) =>
      old.color != color || old.radius != radius || old.to != to;
}

/// The small handle that sticks out of the rail beside the tool or pen in
/// hand, with an arrow the way its options open. Tapping it opens them,
/// as tapping the tool again does; it's gone while a panel is open.
class OptionsHandle extends StatelessWidget {
  const OptionsHandle({required this.onTap, super.key});

  /// How far it sticks out, and how long it is along the rail.
  static const depth = 16.0;
  static const length = 30.0;

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final to = RailPrefs.shared.toPage;
    final flat = axisDirectionToAxis(to) == Axis.vertical;
    const round = Radius.circular(9);
    // The tool says it opens its options: no second button to hear.
    return ExcludeSemantics(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          width: flat ? length : depth,
          height: flat ? depth : length,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: EncoreColors.ink,
            borderRadius: switch (to) {
              AxisDirection.left => const BorderRadius.horizontal(left: round),
              AxisDirection.right => const BorderRadius.horizontal(
                right: round,
              ),
              AxisDirection.up => const BorderRadius.vertical(top: round),
              AxisDirection.down => const BorderRadius.vertical(bottom: round),
            },
          ),
          child: AppIcon(
            switch (to) {
              AxisDirection.left => TablerIcons.chevron_left,
              AxisDirection.right => TablerIcons.chevron_right,
              AxisDirection.up => TablerIcons.chevron_up,
              AxisDirection.down => TablerIcons.chevron_down,
            },
            size: 12,
            color: Colors.white,
          ),
        ),
      ),
    );
  }
}
