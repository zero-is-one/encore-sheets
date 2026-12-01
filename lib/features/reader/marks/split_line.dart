import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import 'score_marks.dart';

/// Half-page turns: a dashed amber line where this page splits (a turn
/// brings the next page's top in above it; while scrolling, a turn stops
/// with it at the top of the screen), with a grab tab at the right edge.
/// Drag the tab to move the split for this page (20–80%); long-press it
/// to reset to the middle.
class SplitLine extends StatelessWidget {
  const SplitLine({
    required this.marks,
    required this.page,
    required this.scale,
    super.key,
  });

  final ScoreMarks marks;
  final int page;
  final double scale;

  @override
  Widget build(BuildContext context) {
    return Positioned.fill(
      child: LayoutBuilder(
        builder: (context, box) {
          final h = box.maxHeight;
          final y = marks.splitOf(page) * h;
          final tab = 30 * scale;
          return Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned(
                left: 0,
                right: 0,
                top: y - 1,
                child: const IgnorePointer(child: _Dashes()),
              ),
              Positioned(
                left: 12 * scale,
                top: y - 18 * scale,
                child: IgnorePointer(
                  child: Text(
                    context.l10n.marksSplitNextPageBelow,
                    style: EncoreText.sans(
                      size: 11 * scale,
                      weight: FontWeight.w600,
                      color: const Color(0xFFB77A06),
                    ),
                  ),
                ),
              ),
              Positioned(
                right: 0,
                top: y - tab / 2,
                child: Tooltip(
                  message: context.l10n.marksSplitTooltip,
                  child: GestureDetector(
                    onVerticalDragUpdate: (d) {
                      marks.splits[page] =
                          (marks.splitOf(page) + d.delta.dy / h).clamp(
                            0.2,
                            0.8,
                          );
                      marks.changed();
                    },
                    onLongPress: () {
                      marks.splits.remove(page);
                      marks.changed();
                    },
                    child: MouseRegion(
                      cursor: SystemMouseCursors.resizeRow,
                      child: Container(
                        width: tab * 0.8,
                        height: tab,
                        decoration: BoxDecoration(
                          color: EncoreColors.amber,
                          borderRadius: BorderRadius.horizontal(
                            left: Radius.circular(6 * scale),
                          ),
                        ),
                        child: Center(
                          child: AppIcon(
                            TablerIcons.grip_horizontal,
                            size: 12 * scale,
                            color: EncoreColors.ink,
                          ),
                        ),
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
}

class _Dashes extends StatelessWidget {
  const _Dashes();

  @override
  Widget build(BuildContext context) =>
      SizedBox(height: 2, child: CustomPaint(painter: _DashPainter()));
}

class _DashPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = EncoreColors.amber
      ..strokeWidth = 2;
    for (var x = 0.0; x < size.width; x += 12) {
      canvas.drawLine(Offset(x, 1), Offset(x + 7, 1), paint);
    }
  }

  @override
  bool shouldRepaint(_DashPainter old) => false;
}
