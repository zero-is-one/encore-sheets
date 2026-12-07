import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../core/theme/encore_colors.dart';
import '../../../../core/theme/encore_theme.dart';
import '../../../../core/widgets/color_parts.dart';
import '../toolbar_parts.dart';
import 'stamp_draft.dart';

/// The stamp maker's drawing area: a see-through checkerboard to draw the
/// stamp on with a finger, stylus or mouse. What a press does follows
/// [StampDraft.padTool]: draw, rub out whole lines, or pick up a line's
/// colour.
class StudioPad extends StatelessWidget {
  const StudioPad({required this.draft, super.key});

  final StampDraft draft;

  @override
  Widget build(BuildContext context) {
    final d = draft;
    return LayoutBuilder(
      builder: (context, box) {
        d.pad = box.biggest;
        void down(Offset p) => switch (d.padTool) {
          PadTool.pen => d.startStroke(p),
          PadTool.eraser => d.startErase(p),
          PadTool.picker => d.pickAt(p),
        };
        void move(Offset p) => switch (d.padTool) {
          PadTool.pen => d.extendStroke(p),
          PadTool.eraser => d.eraseAt(p),
          PadTool.picker => null,
        };
        return ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            // Down starts at once, so a tap leaves a dot.
            onPanDown: (e) => down(e.localPosition),
            onPanUpdate: (e) => move(e.localPosition),
            child: CustomPaint(
              painter: const CheckerPainter(cell: 12),
              foregroundPainter: PadStrokesPainter(d.strokes, d.padScale),
              child: d.strokes.isEmpty
                  ? Center(
                      child: Text(
                        context.l10n.annotationStampDrawHint,
                        style: EncoreText.sans(
                          size: 13,
                          color: const Color(0x80000000),
                        ),
                      ),
                    )
                  : const SizedBox.expand(),
            ),
          ),
        );
      },
    );
  }
}

/// Paints [strokes] (pixels of a drawing area [k] pixels per design
/// point), scaled by [fit] about the origin then moved by [shift].
class PadStrokesPainter extends CustomPainter {
  PadStrokesPainter(
    this.strokes,
    this.k, {
    this.fit = 1,
    this.shift = Offset.zero,
  }) : _count = strokes.fold(0, (n, s) => n + s.points.length);

  final List<PadStroke> strokes;
  final double k;
  final double fit;
  final Offset shift;
  final int _count;

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..save()
      ..translate(shift.dx, shift.dy)
      ..scale(fit);
    for (final s in strokes) {
      if (s.points.isEmpty) continue;
      final paint = Paint()
        ..color = s.color
        ..style = PaintingStyle.stroke
        ..strokeWidth = s.width * k
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round;
      if (s.points.length == 1) {
        canvas.drawCircle(
          s.points.first,
          s.width * k / 2,
          paint..style = PaintingStyle.fill,
        );
        continue;
      }
      final path = Path()..moveTo(s.points.first.dx, s.points.first.dy);
      for (final p in s.points.skip(1)) {
        path.lineTo(p.dx, p.dy);
      }
      canvas.drawPath(path, paint);
    }
    canvas.restore();
  }

  // The strokes list is changed in place, so compare point counts.
  @override
  bool shouldRepaint(PadStrokesPainter old) =>
      old._count != _count ||
      old.strokes.length != strokes.length ||
      old.k != k ||
      old.fit != fit ||
      old.shift != shift ||
      !identical(old.strokes, strokes);
}

/// The drawing tools down the side of the drawing area: Pen, Eraser and
/// Pick colour, then Undo, Redo, Clear and Revert (back to how the maker
/// opened).
class StudioToolStrip extends StatelessWidget {
  const StudioToolStrip({required this.draft, super.key});

  final StampDraft draft;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final d = draft;
    Widget tool(PadTool t, IconData icon, String tip) => ToolbarButton(
      icon: icon,
      tooltip: tip,
      selected: d.padTool == t,
      onTap: () => d.set(() => d.padTool = t),
    );
    Widget act(
      IconData icon,
      String tip,
      VoidCallback? onTap, {
      bool dir = false,
    }) => ToolbarButton(
      icon: icon,
      tooltip: tip,
      directional: dir,
      color: onTap == null ? EncoreColors.white(0.25) : null,
      onTap: onTap ?? () {},
    );
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: EncoreColors.white(0.05),
        borderRadius: BorderRadius.circular(12),
      ),
      child: SingleChildScrollView(
        child: Column(
          spacing: 2,
          children: [
            tool(PadTool.pen, TablerIcons.pencil, l10n.annotationStudioPen),
            tool(
              PadTool.eraser,
              TablerIcons.eraser,
              l10n.annotationStudioErase,
            ),
            tool(
              PadTool.picker,
              TablerIcons.color_picker,
              l10n.annotationStudioPick,
            ),
            Container(
              width: 24,
              height: 1,
              margin: const EdgeInsets.symmetric(vertical: 4),
              color: EncoreColors.white(0.12),
            ),
            act(
              TablerIcons.arrow_back_up,
              l10n.commonUndo,
              d.canUndo ? d.undo : null,
              dir: true,
            ),
            act(
              TablerIcons.arrow_forward_up,
              l10n.commonRedo,
              d.canRedo ? d.redo : null,
              dir: true,
            ),
            act(
              TablerIcons.trash,
              l10n.commonClear,
              d.strokes.isEmpty ? null : d.clearDrawing,
            ),
            act(TablerIcons.restore, l10n.annotationStudioRevert, d.revert),
          ],
        ),
      ),
    );
  }
}
