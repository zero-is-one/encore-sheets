import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../settings/prefs_store.dart';
import 'annotation_session.dart';
import 'rail/annotation_rail.dart';
import 'rail/pen_manager.dart';
import 'rail/rail_layout.dart';
import 'rail/rail_prefs.dart';
import 'rail/tool_settings.dart';
import 'stamps/stamp_maker.dart';
import 'toolbar_panels.dart';
import 'toolbar_parts.dart';

export 'annotation_session.dart';

/// Space kept at the top for the [AnnotationStatusChip].
const _chipSpace = 56.0;

/// The annotation controls over the page: the [AnnotationRail] floating
/// over the page, with its panels beside it, and the
/// [AnnotationStatusChip] at the top, whose × finishes annotating.
///
/// Drag the rail's grip to move it anywhere below the chip; double-tap the
/// grip and it slides to the nearest edge. The place is remembered
/// ([RailPrefs]) as fractions of the area, so it holds through rotation
/// and window resizes.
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

class _AnnotationToolbarLayerState extends State<AnnotationToolbarLayer>
    with SingleTickerProviderStateMixin {
  final _rail = GlobalKey();
  final _anchor = RailAnchorLink();
  late final _session = widget.session ?? AnnotationSession();
  late final _snap = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 220),
  )..addListener(_snapTick);
  Tween<Offset>? _snapPath;
  Size? _area;

  /// The area the rail keeps clear of: a margin, and the status chip.
  EdgeInsets get _insets =>
      EdgeInsets.fromLTRB(12, widget.topInset + _chipSpace, 12, 12);

  /// The room the rail's corner moves in, or null before the first layout.
  Size? get _room {
    final area = _area;
    final rail = (_rail.currentContext?.findRenderObject() as RenderBox?)?.size;
    if (area == null || rail == null) return null;
    return RailLayout.room(area, _insets, rail);
  }

  void _move(DragUpdateDetails d) {
    final room = _room;
    if (room == null) return;
    _snap.stop();
    final at = RailPrefs.shared.at;
    RailPrefs.shared.moveTo(
      Offset(
        room.width > 0 ? at.dx + d.delta.dx / room.width : at.dx,
        room.height > 0 ? at.dy + d.delta.dy / room.height : at.dy,
      ),
    );
  }

  void _drop(DragEndDetails _) => PrefsStore.save();

  /// Double-tapping the grip slides the rail to the nearest edge.
  void _snapToEdge() {
    final room = _room;
    if (room == null) return;
    final at = RailPrefs.shared.at;
    _snapPath = Tween(begin: at, end: RailLayout.nearestEdge(at, room));
    _snap.forward(from: 0).whenCompleteOrCancel(() => PrefsStore.save());
  }

  void _snapTick() {
    final path = _snapPath;
    if (path == null) return;
    RailPrefs.shared.moveTo(
      path.transform(Curves.easeOutCubic.transform(_snap.value)),
    );
  }

  /// The layer is built only while annotating, so this runs however
  /// annotating ends (the chip's ×, a page action, leaving the score): the
  /// popovers close with it and start closed next time.
  @override
  void dispose() {
    _snap.dispose();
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
          _area = box.biggest;
          return Stack(
            children: [
              Positioned.fill(
                child: CustomMultiChildLayout(
                  delegate: RailLayout(
                    at: RailPrefs.shared.at,
                    insets: _insets,
                    anchor: _anchor,
                  ),
                  children: [
                    LayoutId(
                      id: RailLayout.panels,
                      child: SingleChildScrollView(
                        child: ToolbarPanels(
                          session: _session,
                          page: widget.page,
                        ),
                      ),
                    ),
                    LayoutId(
                      id: RailLayout.rail,
                      child: AnnotationRail(
                        key: _rail,
                        anchor: _anchor,
                        session: _session,
                        onGripDoubleTap: _snapToEdge,
                        onDragUpdate: _move,
                        onDragEnd: _drop,
                      ),
                    ),
                  ],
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
              if (_session.penManagerOpen)
                Positioned.fill(child: PenManagerLayer(session: _session)),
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
              style: EncoreText.sans(
                size: TextSize.callout,
                color: EncoreColors.textPrimary,
              ),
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
