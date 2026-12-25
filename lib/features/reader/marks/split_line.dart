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
/// with it at the top of the screen), with a gear dot at its left end and a
/// grab tab at the right edge. Drag the tab to move the split for this page
/// (20–80%); tap the dot for its menu ([showSplitMenu]). The line itself
/// takes no touches, so they reach the page under it. A page set to turn
/// whole draws its line grey.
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
          final hit = 44 * scale;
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
                left: 38 * scale,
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
              // The options dot at the left end of the line.
              Positioned(
                left: 20 * scale - hit / 2,
                top: y - hit / 2,
                child: _SplitDot(
                  color: color,
                  scale: scale,
                  hit: hit,
                  label: l10n.splitOptions,
                  onTap: (at) => _menu(context, at),
                ),
              ),
              Positioned(
                right: 0,
                top: y - tab / 2,
                child: Tooltip(
                  message: l10n.splitDragTooltip,
                  child: _SplitDrag(
                    marks: marks,
                    page: page,
                    height: h,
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
            ],
          );
        },
      ),
    );
  }
}

/// Drags [page]'s split, on a page [height] tall. Saves it when it's let
/// go, or when the page goes from under it (turned by a pedal or Autoturn):
/// the gesture never says so then.
class _SplitDrag extends StatefulWidget {
  const _SplitDrag({
    required this.marks,
    required this.page,
    required this.height,
    required this.child,
  });

  final ScoreMarks marks;
  final int page;
  final double height;
  final Widget child;

  @override
  State<_SplitDrag> createState() => _SplitDragState();
}

class _SplitDragState extends State<_SplitDrag> {
  /// A drag that began on this page is going on, and whether it has moved
  /// the split.
  bool _dragging = false;
  bool _moved = false;

  @override
  void didUpdateWidget(_SplitDrag old) {
    super.didUpdateWidget(old);
    if (old.page != widget.page || !identical(old.marks, widget.marks)) {
      _leave(old.marks);
    }
  }

  @override
  void dispose() {
    _leave(widget.marks);
    super.dispose();
  }

  void _leave(ScoreMarks marks) {
    final moved = _moved;
    _dragging = _moved = false;
    if (!moved) return;
    // Not while building.
    WidgetsBinding.instance.addPostFrameCallback((_) => marks.changed());
  }

  void _move(DragUpdateDetails d) {
    if (!_dragging) return;
    final marks = widget.marks;
    marks.splits[widget.page] =
        (marks.splitOf(widget.page) + d.delta.dy / widget.height).clamp(
          splitMin,
          splitMax,
        );
    _moved = true;
    marks.moving();
  }

  void _end() {
    final moved = _moved;
    _dragging = _moved = false;
    if (moved) widget.marks.changed();
  }

  @override
  Widget build(BuildContext context) => GestureDetector(
    onVerticalDragStart: (_) => _dragging = true,
    onVerticalDragUpdate: _move,
    onVerticalDragEnd: (_) => _end(),
    onVerticalDragCancel: _end,
    child: widget.child,
  );
}

/// The split's options button: a small dot in the line's color with a gear,
/// inside a larger invisible tap target. It grows a little under the pointer.
/// [onTap] gets the global point under the dot, for the menu.
class _SplitDot extends StatefulWidget {
  const _SplitDot({
    required this.color,
    required this.scale,
    required this.hit,
    required this.label,
    required this.onTap,
  });

  final Color color;
  final double scale;
  final double hit;
  final String label;
  final ValueChanged<Offset> onTap;

  @override
  State<_SplitDot> createState() => _SplitDotState();
}

class _SplitDotState extends State<_SplitDot> {
  var _hover = false;

  void _open() {
    final box = context.findRenderObject()! as RenderBox;
    final dot = 10 * widget.scale;
    final c = box.size.center(Offset.zero);
    widget.onTap(box.localToGlobal(c.translate(-dot, dot + 4)));
  }

  @override
  Widget build(BuildContext context) {
    final size = 20 * widget.scale;
    return Semantics(
      button: true,
      label: widget.label,
      onTap: _open,
      excludeSemantics: true,
      child: Tooltip(
        message: widget.label,
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          onEnter: (_) => setState(() => _hover = true),
          onExit: (_) => setState(() => _hover = false),
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: _open,
            child: SizedBox.square(
              dimension: widget.hit,
              child: Center(
                child: AnimatedScale(
                  scale: _hover ? 1.3 : 1,
                  duration: const Duration(milliseconds: 120),
                  child: Container(
                    width: size,
                    height: size,
                    decoration: BoxDecoration(
                      color: widget.color,
                      shape: BoxShape.circle,
                      boxShadow: const [
                        BoxShadow(
                          color: Color(0x2E000000),
                          blurRadius: 4,
                          offset: Offset(0, 1),
                        ),
                      ],
                    ),
                    child: Center(
                      child: AppIcon(
                        TablerIcons.settings,
                        size: 13 * widget.scale,
                        color: EncoreColors.ink,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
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
