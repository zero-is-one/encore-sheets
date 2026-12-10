import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import 'score_marks.dart';
import 'split_menu.dart';

/// Half-page turns: a dashed amber line where this page splits (a turn
/// brings the next page's top in above it; while scrolling, a turn stops
/// with it at the top of the screen), with a grab tab at the right edge.
/// Drag the tab to move the split for this page (20–80%). Hold or
/// double-tap the line or the tab for its menu ([showSplitMenu]). A page
/// set to turn whole draws its line grey.
class SplitLine extends StatelessWidget {
  const SplitLine({
    required this.marks,
    required this.page,
    required this.scale,
    this.pageCount = 1,
    this.lines,
    this.onTurnOff,
    super.key,
  });

  final ScoreMarks marks;
  final int page;
  final double scale;

  /// The score's length, for Use on every page.
  final int pageCount;

  /// This page's lines of music, for Snap to the gap between lines.
  final PageLineSpans? Function()? lines;

  /// Turns Stop at splits off for the score.
  final VoidCallback? onTurnOff;

  void _menu(BuildContext context, Offset at) => showSplitMenu(
    context,
    at: at,
    marks: marks,
    page: page,
    pageCount: pageCount,
    lines: lines,
    onTurnOff: onTurnOff,
  );

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final stops = marks.stopsAt(page);
    final color = stops ? EncoreColors.amber : const Color(0xFFA1A1AA);
    return Positioned.fill(
      child: LayoutBuilder(
        builder: (context, box) {
          final h = box.maxHeight;
          final y = marks.splitOf(page) * h;
          final tab = 30 * scale;
          // Where a double tap went down, for its menu.
          var tapAt = Offset.zero;
          Widget menuOn(Widget child, {HitTestBehavior? behavior}) =>
              GestureDetector(
                behavior: behavior,
                onLongPressStart: (d) => _menu(context, d.globalPosition),
                onDoubleTapDown: (d) => tapAt = d.globalPosition,
                onDoubleTap: () => _menu(context, tapAt),
                child: child,
              );
          return Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned(
                left: 0,
                right: 0,
                top: y - 1,
                child: IgnorePointer(child: _Dashes(color: color)),
              ),
              Positioned(
                left: 12 * scale,
                top: y - 18 * scale,
                child: IgnorePointer(
                  child: Text(
                    stops ? l10n.marksSplitNextPageBelow : l10n.splitNoStop,
                    style: EncoreText.sans(
                      size: 11 * scale,
                      weight: FontWeight.w600,
                      color: stops
                          ? const Color(0xFFB77A06)
                          : const Color(0xFF71717A),
                    ),
                  ),
                ),
              ),
              // The line itself takes a hold or double tap; anything else
              // goes on to the page under it.
              Positioned(
                left: 0,
                right: tab * 0.8,
                top: y - tab / 2,
                height: tab,
                child: menuOn(
                  const SizedBox.expand(),
                  behavior: HitTestBehavior.translucent,
                ),
              ),
              Positioned(
                right: 0,
                top: y - tab / 2,
                child: Tooltip(
                  message: l10n.marksSplitTooltip,
                  child: menuOn(
                    GestureDetector(
                      onVerticalDragUpdate: (d) {
                        marks.splits[page] =
                            (marks.splitOf(page) + d.delta.dy / h).clamp(
                              splitMin,
                              splitMax,
                            );
                        marks.moving();
                      },
                      onVerticalDragEnd: (_) => marks.changed(),
                      child: MouseRegion(
                        cursor: SystemMouseCursors.resizeRow,
                        child: Container(
                          width: tab * 0.8,
                          height: tab,
                          decoration: BoxDecoration(
                            color: color,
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
              ),
            ],
          );
        },
      ),
    );
  }
}

class _Dashes extends StatelessWidget {
  const _Dashes({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) =>
      SizedBox(height: 2, child: CustomPaint(painter: _DashPainter(color)));
}

class _DashPainter extends CustomPainter {
  _DashPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 2;
    for (var x = 0.0; x < size.width; x += 12) {
      canvas.drawLine(Offset(x, 1), Offset(x + 7, 1), paint);
    }
  }

  @override
  bool shouldRepaint(_DashPainter old) => old.color != color;
}
