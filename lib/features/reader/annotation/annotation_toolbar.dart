import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../settings/prefs_store.dart';
import 'annotation_session.dart';
import 'layers/layers_window.dart';
import 'rail/annotation_rail.dart';
import 'rail/options_handle.dart';
import 'rail/pen_manager.dart';
import 'rail/rail_dock.dart';
import 'rail/rail_layout.dart';
import 'rail/rail_places.dart';
import 'rail/rail_prefs.dart';
import 'rail/tool_settings.dart';
import 'stamps/stamp_maker.dart';
import 'toolbar_panels.dart';

export 'annotation_session.dart';

/// Room a flat rail takes along the top of the screen.
const _flatRail = 64.0;

/// What a flat rail with two rows takes on top of one with one row.
const _secondRow = AnnotationRail.stackedHeight - AnnotationRail.thickness;

/// Room the rail at an edge takes there, with its options handle.
const _railRoom = 76.0;

/// The annotation controls over the page: the [AnnotationRail], with its
/// panels beside it. The check at the rail's end finishes annotating.
///
/// Drag the rail's grip to move it anywhere, or to an edge of the screen:
/// there it turns, upright at the sides and flat along the top and bottom
/// ([RailDropZones] shows where it would land). Tap the grip for a map of
/// the four places ([RailPlaceMap]). The place is remembered ([RailPrefs])
/// as fractions of the area, so it holds through rotation and window
/// resizes.
class AnnotationToolbarLayer extends StatefulWidget {
  const AnnotationToolbarLayer({
    required this.page,
    required this.onDone,
    this.session,
    this.topInset = 8,
    this.back,
    super.key,
  });

  final int page;
  final VoidCallback onDone;

  /// The reader's session; the layer makes its own when null.
  final AnnotationSession? session;
  final double topInset;

  /// The reader's Back pill, after an undo went to another page: kept
  /// clear of the rail, wherever that is.
  final Widget? back;

  @override
  State<AnnotationToolbarLayer> createState() => _AnnotationToolbarLayerState();
}

class _AnnotationToolbarLayerState extends State<AnnotationToolbarLayer>
    with TickerProviderStateMixin {
  final _rail = GlobalKey();
  final _anchor = RailAnchorLink();
  late final _session = widget.session ?? AnnotationSession();
  late final _snap = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 220),
  )..addListener(_snapTick);
  Tween<Offset>? _snapPath;

  /// Fades the rail in where it lands turned.
  late final _turned = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 220),
    value: 1,
  );
  final _scroll = ScrollController();
  Size? _area;

  /// Where the grip was taken, and the rail's place then, while dragging.
  ({Offset finger, Offset at})? _grab;
  RailDrop? _drop;

  /// The margin the rail keeps from the edges.
  EdgeInsets get _insets => EdgeInsets.fromLTRB(
    12,
    widget.topInset,
    12,
    math.max(12, MediaQuery.viewPaddingOf(context).bottom),
  );

  /// The margin the Layers window keeps: [_insets], and clear of the rail
  /// where that's at an edge.
  EdgeInsets get _windowInsets =>
      _insets +
      switch (RailPrefs.shared.edge) {
        RailEdge.left => const EdgeInsets.only(left: _railRoom),
        RailEdge.right => const EdgeInsets.only(right: _railRoom),
        RailEdge.top => EdgeInsets.only(top: _railRoom + _moreRoom),
        RailEdge.bottom => EdgeInsets.only(bottom: _railRoom + _moreRoom),
        null => EdgeInsets.zero,
      };

  /// What a flat rail's second row takes, if it has one here.
  double get _moreRoom => AnnotationRail.stacks(context) ? _secondRow : 0;

  Size? get _railSize =>
      (_rail.currentContext?.findRenderObject() as RenderBox?)?.size;

  /// The room the rail's corner moves in, or null before the first layout.
  Size? get _room {
    final area = _area;
    final rail = _railSize;
    if (area == null || rail == null) return null;
    return RailLayout.room(area, _insets, rail);
  }

  Offset _local(Offset global) =>
      (context.findRenderObject()! as RenderBox).globalToLocal(global);

  void _take(DragStartDetails d) {
    _snap.stop();
    _session.update(() {
      _session.closePopovers();
      _session.optionsOpen = false;
    });
    final finger = _local(d.globalPosition);
    setState(() => _grab = (finger: finger, at: RailPrefs.shared.at));
  }

  void _move(DragUpdateDetails d) {
    final grab = _grab;
    final room = _room;
    final rail = _railSize;
    if (grab == null || room == null || rail == null) return;
    final prefs = RailPrefs.shared;
    final finger = _local(d.globalPosition);
    final by = finger - grab.finger;
    prefs.moveTo(
      Offset(
        room.width > 0 ? grab.at.dx + by.dx / room.width : grab.at.dx,
        room.height > 0 ? grab.at.dy + by.dy / room.height : grab.at.dy,
      ),
    );
    final flat = prefs.axis == Axis.horizontal;
    final hidden = _scroll.hasClients ? _scroll.position.maxScrollExtent : 0.0;
    final drop = RailDrop.find(
      finger: finger,
      from: grab.finger,
      area: _area!,
      insets: _insets,
      axis: prefs.axis,
      at: prefs.at,
      length: (flat ? rail.width : rail.height) + hidden,
      thickness: flat ? rail.height : rail.width,
      turned: !AnnotationRail.stacks(context)
          ? null
          : flat
          ? Size(
              AnnotationRail.thickness,
              rail.width + hidden + _secondRowLength,
            )
          : const Size(
              AnnotationRail.stackedWidth,
              AnnotationRail.stackedHeight,
            ),
    );
    if (drop != _drop) setState(() => _drop = drop);
  }

  /// About how long the second row's buttons are on an upright rail.
  static double get _secondRowLength =>
      40.0 *
      (RailPrefs.shared.tools.length + RailPrefs.shared.extras.length + 2);

  void _release(DragEndDetails _) {
    final drop = _drop;
    setState(() {
      _grab = null;
      _drop = null;
    });
    if (drop == null) {
      PrefsStore.save();
    } else {
      _dock(drop.edge, drop.along);
    }
  }

  /// Puts the rail at [edge]: it slides there, or fades in turned.
  void _dock(RailEdge edge, double along) {
    final prefs = RailPrefs.shared;
    final still = MediaQuery.disableAnimationsOf(context);
    _snap.stop();
    if (still || prefs.axis != edge.axis) {
      prefs.dock(edge, along);
      if (!still) _turned.forward(from: 0);
      PrefsStore.save();
      return;
    }
    _snapPath = Tween(begin: prefs.at, end: edge.at(along));
    _snap.forward(from: 0).whenCompleteOrCancel(() => PrefsStore.save());
  }

  void _snapTick() {
    final path = _snapPath;
    if (path == null) return;
    RailPrefs.shared.moveTo(
      path.transform(Curves.easeOutCubic.transform(_snap.value)),
    );
  }

  /// The rail's ends that don't scroll: the grip, and the check with its
  /// rule. A flat rail runs the reading way. The second of two rows, the
  /// one without the pens, has neither.
  ({double start, double end}) _ends(BuildContext context, Axis axis) {
    if (axis == Axis.horizontal &&
        AnnotationRail.stacks(context) &&
        _session.tool != AnnotationTool.pencil) {
      return (start: 0, end: 0);
    }
    const grip = 37.0, check = 58.0;
    final turned =
        axis == Axis.horizontal &&
        Directionality.of(context) == TextDirection.rtl;
    return turned ? (start: check, end: grip) : (start: grip, end: check);
  }

  /// The layer is built only while annotating, so this runs however
  /// annotating ends (the rail's check, a page action, leaving the score): the
  /// popovers close with it and start closed next time.
  @override
  void dispose() {
    _snap.dispose();
    _turned.dispose();
    _scroll.dispose();
    _session.closePopovers();
    leaveStampMaker();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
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
          final prefs = RailPrefs.shared;
          final opener = AnnotationRail.openerOf(_session);
          // The stamp magnifier stays below a rail along the top.
          _session.topInset =
              widget.topInset +
              (prefs.edge == RailEdge.top ? _flatRail + _moreRoom : 0);
          return Stack(
            children: [
              // Under the rail and its panels.
              if (_session.ink case final ink?)
                Positioned.fill(
                  key: const ValueKey(#layers),
                  child: LayersWindow(ink: ink, insets: _windowInsets),
                ),
              if (_grab != null)
                Positioned.fill(child: RailDropZones(drop: _drop)),
              Positioned.fill(
                key: const ValueKey(#rail),
                child: CustomMultiChildLayout(
                  delegate: RailLayout(
                    at: prefs.at,
                    axis: prefs.axis,
                    insets: _insets,
                    anchor: _anchor,
                    toPage: prefs.toPage,
                    held: (opener, _session.tool, AnnotationSession.penIndex),
                    ends: _ends(context, prefs.axis),
                    textDirection: Directionality.of(context),
                    relayout: _scroll,
                  ),
                  children: [
                    // First, so an open panel goes over it.
                    if (widget.back case final back?)
                      LayoutId(id: RailLayout.pill, child: back),
                    LayoutId(
                      id: RailLayout.panels,
                      child: SingleChildScrollView(
                        child: _session.placing
                            ? RailPlaceMap(
                                current: prefs.edge,
                                onPick: (edge) => _dock(edge, 0.5),
                              )
                            : ToolbarPanels(
                                session: _session,
                                page: widget.page,
                              ),
                      ),
                    ),
                    LayoutId(
                      id: RailLayout.rail,
                      child: FadeTransition(
                        opacity: _turned,
                        child: AnnotationRail(
                          key: _rail,
                          anchor: _anchor,
                          scroll: _scroll,
                          session: _session,
                          onDone: widget.onDone,
                          onDragStart: _take,
                          onDragUpdate: _move,
                          onDragEnd: _release,
                        ),
                      ),
                    ),
                    // While a note is typed its options can't open.
                    if (opener == null && _session.textEdit == null)
                      LayoutId(
                        id: RailLayout.handle,
                        child: FadeTransition(
                          opacity: _turned,
                          child: OptionsHandle(
                            onTap: () => _session.tapTool(_session.tool),
                          ),
                        ),
                      ),
                  ],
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
