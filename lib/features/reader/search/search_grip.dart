import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';

/// The search popover's bottom edge: drag to resize, double tap to reach
/// down again.
class SearchGrip extends StatelessWidget {
  const SearchGrip({
    required this.onStart,
    required this.onDrag,
    required this.onEnd,
    required this.onReset,
    super.key,
  });

  final VoidCallback onStart;

  /// Moved this far down since the last call.
  final ValueChanged<double> onDrag;
  final VoidCallback onEnd;
  final VoidCallback onReset;

  @override
  Widget build(BuildContext context) => Semantics(
    label: context.l10n.searchResize,
    child: MouseRegion(
      cursor: SystemMouseCursors.resizeRow,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onVerticalDragStart: (_) => onStart(),
        onVerticalDragUpdate: (d) => onDrag(d.delta.dy),
        onVerticalDragEnd: (_) => onEnd(),
        onDoubleTap: onReset,
        child: Container(
          height: 24,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            border: Border(top: BorderSide(color: EncoreColors.divider)),
          ),
          child: Container(
            width: 44,
            height: 5,
            decoration: BoxDecoration(
              color: EncoreColors.iconFaint,
              borderRadius: BorderRadius.circular(3),
            ),
          ),
        ),
      ),
    ),
  );
}
