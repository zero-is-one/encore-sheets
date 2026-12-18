import 'package:material_ui/material_ui.dart';

import '../../../core/theme/encore_colors.dart';

/// An amber outline around [spot] (page fractions) that fades away: what
/// an undo or redo changed on the page the reader just went to.
class UndoOutline extends StatelessWidget {
  const UndoOutline({required this.spot, super.key});

  final Rect spot;

  static const shown = Duration(milliseconds: 1600);

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: LayoutBuilder(
      builder: (context, box) {
        final s = box.biggest;
        final r = Rect.fromLTRB(
          spot.left * s.width,
          spot.top * s.height,
          spot.right * s.width,
          spot.bottom * s.height,
        ).inflate(6);
        return Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned.fromRect(
              rect: r,
              child: TweenAnimationBuilder<double>(
                tween: Tween(begin: 1, end: 0),
                duration: shown,
                curve: const Interval(0.6, 1),
                builder: (context, t, _) => DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: EncoreColors.amber.withValues(alpha: t),
                      width: 2,
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    ),
  );
}
