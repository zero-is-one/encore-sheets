import 'package:flutter/gestures.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../core/theme/encore_colors.dart';
import '../../../../core/theme/encore_theme.dart';
import '../rail/option_parts.dart';
import '../toolbar_parts.dart';
import 'stamp_draft.dart';
import 'stamp_maker_parts.dart';
import 'stamp_prefs.dart';

/// The stamp maker's drawing area: paper to draw the stamp on with a
/// finger, stylus or mouse. What a press does follows
/// [StampDraft.padTool]: draw, rub out whole lines, or pick up a line's
/// colour.
class StudioPad extends StatefulWidget {
  const StudioPad({required this.draft, super.key});

  final StampDraft draft;

  @override
  State<StudioPad> createState() => _StudioPadState();
}

class _StudioPadState extends State<StudioPad> {
  /// The press drawing; others are left out.
  int? _pointer;

  void _up(PointerEvent e) {
    if (e.pointer == _pointer) _pointer = null;
  }

  @override
  Widget build(BuildContext context) {
    final d = widget.draft;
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
        return StampPaper(
          // The pad takes every press on it: the sheet it's in doesn't
          // scroll under a stroke.
          child: RawGestureDetector(
            behavior: HitTestBehavior.opaque,
            gestures: {
              EagerGestureRecognizer:
                  GestureRecognizerFactoryWithHandlers<EagerGestureRecognizer>(
                    EagerGestureRecognizer.new,
                    (_) {},
                  ),
            },
            child: Listener(
              behavior: HitTestBehavior.opaque,
              // Down starts at once, so a tap leaves a dot.
              onPointerDown: (e) {
                if (_pointer != null) return;
                _pointer = e.pointer;
                down(e.localPosition);
              },
              onPointerMove: (e) {
                if (e.pointer == _pointer) move(e.localPosition);
              },
              onPointerUp: _up,
              onPointerCancel: _up,
              child: CustomPaint(
                foregroundPainter: PadStrokesPainter(d.strokes, d.padScale),
                child: d.strokes.isEmpty
                    ? Center(
                        child: Text(
                          context.l10n.annotationStampDrawHint,
                          style: EncoreText.sans(
                            size: TextSize.callout,
                            color: EncoreColors.shadow,
                          ),
                        ),
                      )
                    : const SizedBox.expand(),
              ),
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

/// The Draw tab's tools, in one row under the paper: Pen, Eraser and
/// Pick colour; thin, medium and thick lines; the pen's color; then
/// Undo, Redo, Clear and Revert (back to how the maker opened).
class StudioDrawTools extends StatelessWidget {
  const StudioDrawTools({required this.draft, super.key});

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
    }) =>
        ToolbarButton(icon: icon, tooltip: tip, directional: dir, onTap: onTap);
    final widthTips = [
      l10n.annotationStampLineThin,
      l10n.annotationStampLineMedium,
      l10n.annotationStampLineThick,
    ];
    final pen = d.pen.toColor();
    void usePen(void Function() change) => d.set(() {
      change();
      d.padTool = PadTool.pen;
    });
    return MakerToolRow(
      children: [
        tool(PadTool.pen, TablerIcons.pencil, l10n.annotationStudioPen),
        tool(PadTool.eraser, TablerIcons.eraser, l10n.annotationStudioErase),
        tool(
          PadTool.picker,
          TablerIcons.color_picker,
          l10n.annotationStudioPick,
        ),
        const MakerToolGap(),
        for (final (i, w) in drawLineWidths.indexed)
          ToolbarButton(
            tooltip: widthTips[i],
            selected: d.penWidth == w,
            glyph: (c) => Container(
              width: 3 + w * 1.6,
              height: 3 + w * 1.6,
              decoration: BoxDecoration(color: c, shape: BoxShape.circle),
            ),
            onTap: () => usePen(() => d.penWidth = w),
          ),
        const MakerToolGap(),
        OptionColors(
          colors: stampColors,
          selected: pen,
          oneLine: true,
          onPick: (c) {
            if (c != null) usePen(() => d.pen = HSVColor.fromColor(c));
          },
          onCustom: (c) => usePen(() {
            d.pen = HSVColor.fromColor(c.withAlpha(255));
            // Fully see-through would draw nothing.
            d.penAlpha = c.a.clamp(0.1, 1);
          }),
        ),
        const MakerToolGap(),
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
    );
  }
}
