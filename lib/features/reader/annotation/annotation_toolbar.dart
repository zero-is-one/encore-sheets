import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/widgets/encore_widgets.dart';
import 'annotation_more_row.dart';
import 'annotation_session.dart';
import 'stamps/stamp_maker.dart';
import 'toolbar_panels.dart';
import 'toolbar_parts.dart';

export 'annotation_session.dart';

/// Annotation toolbar. Easy by default: one row with pencil, highlighter
/// and eraser, three colours, undo and redo, More and Done, with drag
/// handles at both ends. More adds a second row ([AnnotationMoreRow]).
/// Whether More was left open is remembered for the next annotation
/// session (in memory for now).
///
/// The page draws with the chosen tool (see `InkCanvas`). Done keeps the
/// ink; Discard changes undoes this session's ink first. The tool lives in
/// [session], so the page can act on it (links, copying printed music).
class AnnotationToolbar extends StatefulWidget {
  const AnnotationToolbar({
    required this.page,
    required this.session,
    required this.onDone,
    this.onDragStart,
    this.onDragUpdate,
    super.key,
  });

  /// 1-based page being annotated.
  final int page;
  final AnnotationSession session;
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

  AnnotationSession get _s => widget.session;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([_s, ?_s.ink]),
      builder: (context, _) => FittedBox(
        fit: BoxFit.scaleDown,
        child: FrostedPanel(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
          child: IntrinsicWidth(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _mainRow(context.l10n),
                if (_expanded) ...[
                  Divider(height: 1, color: EncoreColors.white(0.08)),
                  AnnotationMoreRow(
                    session: _s,
                    page: widget.page,
                    preset: _s.preset,
                    ruler: _s.ruler,
                    onPreset: (i) => _s.update(() {
                      _s.preset = i;
                      if (_s.tool == AnnotationTool.eraser) {
                        _s.choose(AnnotationTool.pencil);
                      }
                    }),
                    onRuler: () => _s.update(() => _s.ruler = !_s.ruler),
                    onClearPage: () =>
                        _s.ink?.setPage(widget.page - 1, const []),
                    onDiscard: () {
                      _s.ink?.revertTo(_s.startedAt);
                      widget.onDone();
                    },
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _toolButton(AnnotationTool t, IconData icon, String tooltip) =>
      ToolbarButton(
        icon: icon,
        tooltip: tooltip,
        selected: _s.tool == t,
        onTap: () => _s.choose(t),
      );

  Widget _grip() => ToolbarGrip(
    onDragStart: widget.onDragStart,
    onDragUpdate: widget.onDragUpdate,
  );

  Widget _mainRow(AppLocalizations l10n) => SizedBox(
    height: 48,
    child: Row(
      children: [
        _grip(),
        _toolButton(
          AnnotationTool.pencil,
          TablerIcons.pencil,
          l10n.annotationToolPencil,
        ),
        _toolButton(
          AnnotationTool.highlighter,
          TablerIcons.highlight,
          l10n.annotationToolHighlighter,
        ),
        _toolButton(
          AnnotationTool.eraser,
          TablerIcons.eraser,
          l10n.annotationToolEraser,
        ),
        const ToolbarDivider(),
        for (final (i, c) in quickColors.indexed)
          ColorDot(
            color: c,
            selected: _s.preset == null && _s.quickColor == i,
            onTap: () => _s.update(() {
              _s.quickColor = i;
              _s.preset = null;
              if (_s.tool == AnnotationTool.eraser) {
                _s.choose(AnnotationTool.pencil);
              }
            }),
          ),
        const ToolbarDivider(),
        ToolbarButton(
          icon: TablerIcons.arrow_back_up,
          directional: true,
          tooltip: l10n.commonUndo,
          onTap: () => _s.ink?.undo(),
        ),
        ToolbarButton(
          icon: TablerIcons.arrow_forward_up,
          directional: true,
          tooltip: l10n.commonRedo,
          onTap: () => _s.ink?.redo(),
        ),
        const ToolbarDivider(),
        const Spacer(),
        ToolbarPill(
          label: _expanded ? l10n.annotationLess : l10n.annotationMore,
          icon: _expanded ? TablerIcons.chevron_up : TablerIcons.chevron_down,
          onTap: () => setState(() => _expanded = !_expanded),
        ),
        const SizedBox(width: 6),
        ToolbarPill(
          label: l10n.commonDone,
          primary: true,
          onTap: widget.onDone,
        ),
        _grip(),
      ],
    ),
  );
}

/// Places the [AnnotationToolbar] over the page, top centre at first, and
/// lets the user drag it anywhere by its handles; its panels (layers, pen
/// editor, tool hints) open under it. It stays fully on screen, below
/// [topInset]; when the available area changes size (rotation, window
/// resize) it returns to the top centre.
class AnnotationToolbarLayer extends StatefulWidget {
  const AnnotationToolbarLayer({
    required this.page,
    required this.onDone,
    this.session,
    this.topInset = 8,
    super.key,
  });

  final int page;
  final VoidCallback onDone;

  /// The reader's session; the layer makes its own when null.
  final AnnotationSession? session;
  final double topInset;

  @override
  State<AnnotationToolbarLayer> createState() => _AnnotationToolbarLayerState();
}

class _AnnotationToolbarLayerState extends State<AnnotationToolbarLayer> {
  final _bar = GlobalKey();
  late final _session = widget.session ?? AnnotationSession();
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

  /// The layer is built only while annotating, so this runs however
  /// annotating ends (Done, Discard, a page action, leaving the score): the
  /// Layers popover closes with it and starts closed next time.
  @override
  void dispose() {
    _session.layersOpen = false;
    closeStampMaker();
    super.dispose();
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
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  AnnotationToolbar(
                    key: _bar,
                    page: widget.page,
                    session: _session,
                    onDone: widget.onDone,
                    onDragStart: (d) => _last = d.globalPosition,
                    onDragUpdate: _move,
                  ),
                  ToolbarPanels(session: _session),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
