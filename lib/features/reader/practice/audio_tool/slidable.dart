import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/widgets/focus_ring.dart';

/// Something dragged along the sound that the arrow keys and screen readers
/// move too, a step at a time.
class Slidable extends StatelessWidget {
  const Slidable({
    required this.label,
    required this.said,
    required this.onStep,
    required this.child,
    super.key,
  });

  final String label;

  /// Where it is (0), or would be a step on (−1 or +1), read aloud.
  final String Function(int step) said;

  /// −1 or +1.
  final ValueChanged<int> onStep;
  final Widget child;

  @override
  Widget build(BuildContext context) => Semantics(
    slider: true,
    container: true,
    label: label,
    value: said(0),
    increasedValue: said(1),
    decreasedValue: said(-1),
    onIncrease: () => onStep(1),
    onDecrease: () => onStep(-1),
    child: FocusRing(
      radius: 8,
      child: Focus(
        onKeyEvent: (_, event) {
          if (event is KeyUpEvent) return KeyEventResult.ignored;
          final d = switch (event.logicalKey) {
            LogicalKeyboardKey.arrowLeft || LogicalKeyboardKey.arrowDown => -1,
            LogicalKeyboardKey.arrowRight || LogicalKeyboardKey.arrowUp => 1,
            _ => 0,
          };
          if (d == 0) return KeyEventResult.ignored;
          onStep(d);
          return KeyEventResult.handled;
        },
        child: child,
      ),
    ),
  );
}
