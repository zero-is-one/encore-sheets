import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/encore_colors.dart';
import '../../../core/widgets/encore_widgets.dart';
import 'drawing_presets.dart';
import 'toolbar_parts.dart';

/// Drawing tools. The first three are always on the bar; the rest live in
/// the More row.
enum AnnotationTool {
  pencil,
  highlighter,
  eraser,
  stamps,
  shapes,
  text,
  select,
}

/// The bar's three quick colours.
const quickColors = <Color>[
  Color(0xFF111111),
  Color(0xFFDC2626),
  Color(0xFF2563EB),
];

/// Annotation toolbar. Easy by default: one row with pencil, highlighter
/// and eraser, three colours, undo and redo, More and Done, with drag
/// handles at both ends. More adds a second row: stamps, shapes, text,
/// selection, ruler, saved pens with +, clear page, layers and discard.
/// Whether More was left open is remembered for the next annotation
/// session (in memory for now).
///
/// UI only: tools highlight when chosen but nothing is drawn; Done and
/// discard both leave annotation mode ([onDone]).
class AnnotationToolbar extends StatefulWidget {
  const AnnotationToolbar({
    required this.page,
    required this.onDone,
    this.onDragStart,
    this.onDragUpdate,
    super.key,
  });

  /// 1-based page being annotated.
  final int page;
  final VoidCallback onDone;

  /// Forwarded from the drag handles, so a parent can move the bar.
  final GestureDragStartCallback? onDragStart;
  final GestureDragUpdateCallback? onDragUpdate;

  @override
  State<AnnotationToolbar> createState() => _AnnotationToolbarState();
}

class _AnnotationToolbarState extends State<AnnotationToolbar> {
  /// Kept across annotation sessions, so power users open More once.
  static bool _expanded = false;

  AnnotationTool _tool = AnnotationTool.pencil;
  int _color = 0;

  /// Saved pen chosen in the More row, or null for a quick colour.
  int? _preset;

  /// The ruler is shown or hidden, independent of the drawing tool.
  bool _ruler = false;

  @override
  Widget build(BuildContext context) {
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: FrostedPanel(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
        child: IntrinsicWidth(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _mainRow(),
              if (_expanded) ...[
                Divider(height: 1, color: EncoreColors.white(0.08)),
                _moreRow(),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _toolButton(AnnotationTool t, IconData icon, String tooltip) =>
      ToolbarButton(
        icon: icon,
        tooltip: tooltip,
        selected: _tool == t,
        onTap: () => setState(() => _tool = t),
      );

  Widget _grip() => ToolbarGrip(
    onDragStart: widget.onDragStart,
    onDragUpdate: widget.onDragUpdate,
  );

  Widget _mainRow() => SizedBox(
    height: 48,
    child: Row(
      children: [
        _grip(),
        _toolButton(AnnotationTool.pencil, TablerIcons.pencil, 'Pencil'),
        _toolButton(
          AnnotationTool.highlighter,
          TablerIcons.highlight,
          'Highlighter',
        ),
        _toolButton(AnnotationTool.eraser, TablerIcons.eraser, 'Eraser'),
        const ToolbarDivider(),
        for (final (i, c) in quickColors.indexed)
          ColorDot(
            color: c,
            selected: _preset == null && _color == i,
            onTap: () => setState(() {
              _color = i;
              _preset = null;
            }),
          ),
        const ToolbarDivider(),
        ToolbarButton(
          icon: TablerIcons.arrow_back_up,
          tooltip: 'Undo',
          onTap: () {},
        ),
        ToolbarButton(
          icon: TablerIcons.arrow_forward_up,
          tooltip: 'Redo',
          onTap: () {},
        ),
        const ToolbarDivider(),
        const Spacer(),
        ToolbarPill(
          label: _expanded ? 'Less' : 'More',
          icon: _expanded ? TablerIcons.chevron_up : TablerIcons.chevron_down,
          onTap: () => setState(() => _expanded = !_expanded),
        ),
        const SizedBox(width: 6),
        ToolbarPill(label: 'Done', primary: true, onTap: widget.onDone),
        _grip(),
      ],
    ),
  );

  Widget _moreRow() => SizedBox(
    height: 48,
    child: Row(
      children: [
        const SizedBox(width: 32),
        // Stamps: a flat sign, as on the stamps panel.
        ToolbarButton(
          label: '♭',
          tooltip: 'Stamps',
          selected: _tool == AnnotationTool.stamps,
          onTap: () => setState(() => _tool = AnnotationTool.stamps),
        ),
        _toolButton(AnnotationTool.shapes, TablerIcons.vector_spline, 'Shapes'),
        _toolButton(AnnotationTool.text, TablerIcons.cursor_text, 'Text'),
        _toolButton(AnnotationTool.select, TablerIcons.marquee_2, 'Select'),
        ToolbarButton(
          icon: TablerIcons.ruler_2,
          tooltip: 'Ruler',
          selected: _ruler,
          onTap: () => setState(() => _ruler = !_ruler),
        ),
        const ToolbarDivider(),
        for (final (i, p) in samplePresets.indexed)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2),
            child: PresetSwatch(
              preset: p,
              selected: _preset == i,
              onTap: () => setState(() {
                _preset = i;
                if (_tool == AnnotationTool.eraser) {
                  _tool = AnnotationTool.pencil;
                }
              }),
            ),
          ),
        ToolbarButton(
          icon: TablerIcons.plus,
          tooltip: 'Save pen',
          color: EncoreColors.amber,
          onTap: () {},
        ),
        const ToolbarDivider(),
        const Spacer(),
        ToolbarButton(
          icon: TablerIcons.trash,
          tooltip: 'Clear page',
          onTap: () {},
        ),
        ToolbarButton(
          icon: TablerIcons.stack_2,
          tooltip: 'Layers (page ${widget.page}, layer 1)',
          onTap: () {},
        ),
        ToolbarButton(
          icon: TablerIcons.x,
          tooltip: 'Discard changes',
          onTap: widget.onDone,
        ),
        const SizedBox(width: 32),
      ],
    ),
  );
}

/// Places the [AnnotationToolbar] over the page, top centre at first, and
/// lets the user drag it anywhere by its handles. It stays fully on
/// screen, below [topInset]; when the available area changes size
/// (rotation, window resize) it returns to the top centre.
class AnnotationToolbarLayer extends StatefulWidget {
  const AnnotationToolbarLayer({
    required this.page,
    required this.onDone,
    this.topInset = 8,
    super.key,
  });

  final int page;
  final VoidCallback onDone;
  final double topInset;

  @override
  State<AnnotationToolbarLayer> createState() => _AnnotationToolbarLayerState();
}

class _AnnotationToolbarLayerState extends State<AnnotationToolbarLayer> {
  final _bar = GlobalKey();
  Offset _offset = Offset.zero;
  Offset _last = Offset.zero;
  Size? _area;

  void _move(DragUpdateDetails d) {
    final delta = d.globalPosition - _last;
    _last = d.globalPosition;
    final area = _area;
    final bar = _bar.currentContext?.findRenderObject() as RenderBox?;
    if (area == null || bar == null) return;
    // Where the bar sits untranslated (top centre), worked out from sizes
    // rather than read back from layout: several moves can arrive before
    // the next frame lays the bar out again.
    final home = Offset((area.width - bar.size.width) / 2, widget.topInset);
    final maxX = (area.width - bar.size.width).clamp(0.0, double.infinity);
    final maxY = (area.height - bar.size.height).clamp(
      widget.topInset,
      double.infinity,
    );
    final at = home + _offset + delta;
    final to = Offset(
      at.dx.clamp(0.0, maxX),
      at.dy.clamp(widget.topInset, maxY),
    );
    setState(() => _offset = to - home);
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) {
        if (_area != box.biggest) {
          _area = box.biggest;
          _offset = Offset.zero;
        }
        // The translate wraps the whole layer, not just the bar: hit tests
        // stop at a box's own bounds, so a bar translated inside the
        // Padding would stop taking touches once moved off its start.
        return Transform.translate(
          offset: _offset,
          child: Align(
            alignment: Alignment.topCenter,
            child: Padding(
              padding: EdgeInsets.fromLTRB(8, widget.topInset, 8, 8),
              child: AnnotationToolbar(
                key: _bar,
                page: widget.page,
                onDone: widget.onDone,
                onDragStart: (d) => _last = d.globalPosition,
                onDragUpdate: _move,
              ),
            ),
          ),
        );
      },
    );
  }
}
