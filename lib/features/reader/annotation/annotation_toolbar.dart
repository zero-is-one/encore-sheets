import 'dart:math' as math;

import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../settings/prefs_store.dart';
import 'annotation_session.dart';
import 'rail/annotation_rail.dart';
import 'rail/rail_prefs.dart';
import 'rail/tool_settings.dart';
import 'stamps/stamp_maker.dart';
import 'toolbar_panels.dart';
import 'toolbar_parts.dart';

export 'annotation_session.dart';

/// Space kept at the top for the [AnnotationStatusChip].
const _chipSpace = 56.0;

/// The annotation controls over the page: the [AnnotationRail] floating
/// at the left or right edge, with its panels beside it, and the
/// [AnnotationStatusChip] at the top, whose × finishes annotating.
///
/// Drag the rail's grip to move it up and down, or across: let go past
/// the middle and it docks on the other edge. Tapping the grip sends it
/// there too. The edge is remembered ([RailPrefs]); the height returns to
/// the middle when the area changes size (rotation, window resize).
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
  final _rail = GlobalKey();
  late final _session = widget.session ?? AnnotationSession();

  /// The rail's distance from the middle of its edge, and how far it has
  /// been dragged across while the grip is held.
  double _dy = 0;
  double _dragX = 0;
  Size? _area;

  Size? get _railSize =>
      (_rail.currentContext?.findRenderObject() as RenderBox?)?.size;

  void _swap() {
    RailPrefs.shared.swapSide();
    PrefsStore.save();
  }

  void _move(DragUpdateDetails d) {
    final area = _area;
    final rail = _railSize;
    if (area == null || rail == null) return;
    final room = area.height - widget.topInset - _chipSpace - 12;
    final limit = math.max(0.0, (room - rail.height) / 2);
    setState(() {
      _dy = (_dy + d.delta.dy).clamp(-limit, limit);
      _dragX += d.delta.dx;
    });
  }

  /// Let go: past the middle of the area, the rail docks on that side.
  void _drop(DragEndDetails _) {
    final area = _area;
    final rail = _railSize;
    if (area != null && rail != null) {
      final right = RailPrefs.shared.right;
      final centre = right
          ? area.width - 12 - rail.width / 2 + _dragX
          : 12 + rail.width / 2 + _dragX;
      RailPrefs.shared.setRight(centre > area.width / 2);
      if (RailPrefs.shared.right != right) PrefsStore.save();
    }
    setState(() => _dragX = 0);
  }

  /// The layer is built only while annotating, so this runs however
  /// annotating ends (the chip's ×, a page action, leaving the score): the
  /// popovers close with it and start closed next time.
  @override
  void dispose() {
    _session.closePopovers();
    closeStampMaker();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // The status chip's foot: the stamp magnifier stays below it.
    _session.topInset = widget.topInset + _chipSpace;
    return ListenableBuilder(
      listenable: Listenable.merge([
        _session,
        ?_session.ink,
        RailPrefs.shared,
        ToolSettings.shared,
      ]),
      builder: (context, _) => LayoutBuilder(
        builder: (context, box) {
          if (_area != box.biggest) {
            _area = box.biggest;
            _dy = 0;
          }
          final right = RailPrefs.shared.right;
          final rail = AnnotationRail(
            key: _rail,
            session: _session,
            onGripTap: _swap,
            onDragUpdate: _move,
            onDragEnd: _drop,
          );
          final panels = ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: math.max(0, box.maxWidth - 100),
              maxHeight: math.max(
                0,
                box.maxHeight - widget.topInset - _chipSpace - 12,
              ),
            ),
            child: SingleChildScrollView(
              child: ToolbarPanels(session: _session, page: widget.page),
            ),
          );
          const gap = SizedBox(width: 10);
          return Stack(
            children: [
              // The translate wraps the whole area, not just the rail: hit
              // tests stop at a box's own bounds, so a rail translated
              // inside its padding would stop taking touches once moved.
              Positioned.fill(
                child: Transform.translate(
                  offset: Offset(_dragX, _dy),
                  child: Align(
                    alignment: right
                        ? Alignment.centerRight
                        : Alignment.centerLeft,
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(
                        12,
                        widget.topInset + _chipSpace,
                        12,
                        12,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        textDirection: TextDirection.ltr,
                        children: right
                            ? [Flexible(child: panels), gap, rail]
                            : [rail, gap, Flexible(child: panels)],
                      ),
                    ),
                  ),
                ),
              ),
              Align(
                alignment: Alignment.topCenter,
                child: Padding(
                  padding: EdgeInsets.only(top: widget.topInset),
                  child: AnnotationStatusChip(
                    page: widget.page,
                    onDone: widget.onDone,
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

/// A small chip at the top while annotating: what is being marked up (page
/// and layer), and a × that finishes annotating.
class AnnotationStatusChip extends StatelessWidget {
  const AnnotationStatusChip({
    required this.page,
    required this.onDone,
    super.key,
  });

  final int page;
  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final layers = AnnotationSession.layers;
    final layer = layers.isEmpty
        ? ''
        : layers[AnnotationSession.activeLayer.clamp(0, layers.length - 1)]
              .name;
    return FrostedPanel(
      radius: 22,
      padding: const EdgeInsets.fromLTRB(14, 2, 2, 2),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: const BoxDecoration(
              color: EncoreColors.amber,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 10),
          Flexible(
            child: Text(
              l10n.annotationStatus(page, layer),
              overflow: TextOverflow.ellipsis,
              style: EncoreText.sans(size: 13, color: EncoreColors.white(0.9)),
            ),
          ),
          const SizedBox(width: 6),
          ToolbarButton(
            icon: TablerIcons.x,
            tooltip: l10n.annotationFinish,
            onTap: onDone,
          ),
        ],
      ),
    );
  }
}
