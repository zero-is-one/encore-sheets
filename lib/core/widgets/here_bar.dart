import 'package:material_ui/material_ui.dart';

import '../theme/encore_colors.dart';

/// A row with a short white bar at its start while [here]: the score, piece
/// or bookmark the reader is on. Goes with an [EncoreColors.hereFill] row,
/// and never means chosen, which is amber.
class HereBar extends StatelessWidget {
  const HereBar({required this.here, required this.child, super.key});

  final bool here;
  final Widget child;

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.passthrough,
    children: [
      child,
      if (here)
        const PositionedDirectional(
          start: 0,
          top: 7,
          bottom: 7,
          width: 3,
          child: IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: EncoreColors.here,
                borderRadius: BorderRadius.all(Radius.circular(2)),
              ),
            ),
          ),
        ),
    ],
  );
}
