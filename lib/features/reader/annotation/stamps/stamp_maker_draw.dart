import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../core/theme/encore_colors.dart';
import '../../../../core/theme/encore_theme.dart';
import '../toolbar_parts.dart';
import 'stamp_draft.dart';
import 'stamp_maker_parts.dart';

/// The stamp maker's Draw tab: a paper area to draw the stamp on with a
/// finger, stylus or mouse, with Undo and Clear.
class StampDrawPad extends StatelessWidget {
  const StampDrawPad({required this.draft, super.key});

  final StampDraft draft;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final d = draft;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        AspectRatio(
          aspectRatio: 7 / 4,
          child: LayoutBuilder(
            builder: (context, box) {
              d.pad = box.biggest;
              final lineWidth = drawLineWidth * box.maxWidth / drawPadWidth;
              return StampPaper(
                height: box.maxHeight,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onPanStart: (e) =>
                      d.set(() => d.strokes.add([e.localPosition])),
                  onPanUpdate: (e) =>
                      d.set(() => d.strokes.last.add(e.localPosition)),
                  child: CustomPaint(
                    painter: _StrokesPainter(d.strokes, lineWidth),
                    child: d.strokes.isEmpty
                        ? Center(
                            child: Text(
                              l10n.annotationStampDrawHint,
                              style: EncoreText.sans(
                                size: 13,
                                color: const Color(0x66000000),
                              ),
                            ),
                          )
                        : const SizedBox.expand(),
                  ),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            ToolbarButton(
              icon: TablerIcons.arrow_back_up,
              tooltip: l10n.commonUndo,
              onTap: () => d.set(() {
                if (d.strokes.isNotEmpty) d.strokes.removeLast();
              }),
            ),
            ToolbarButton(
              icon: TablerIcons.eraser,
              tooltip: l10n.commonClear,
              onTap: () => d.set(d.strokes.clear),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                l10n.annotationStampColourHint,
                textAlign: TextAlign.end,
                style: EncoreText.sans(
                  size: 12,
                  color: EncoreColors.white(0.5),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _StrokesPainter extends CustomPainter {
  _StrokesPainter(this.strokes, this.width)
    : _count = strokes.fold(0, (n, s) => n + s.length);

  final List<List<Offset>> strokes;
  final double width;
  final int _count;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0xFF111111)
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    for (final s in strokes) {
      if (s.length == 1) {
        canvas.drawCircle(
          s.first,
          width / 2,
          paint..style = PaintingStyle.fill,
        );
        paint.style = PaintingStyle.stroke;
        continue;
      }
      final path = Path()..moveTo(s.first.dx, s.first.dy);
      for (final p in s.skip(1)) {
        path.lineTo(p.dx, p.dy);
      }
      canvas.drawPath(path, paint);
    }
  }

  // The strokes list is changed in place, so compare point counts.
  @override
  bool shouldRepaint(_StrokesPainter old) =>
      old._count != _count || old.width != width;
}
