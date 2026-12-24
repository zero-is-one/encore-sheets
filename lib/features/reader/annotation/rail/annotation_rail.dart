import 'package:flutter/gestures.dart' show DragStartBehavior;
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../core/theme/encore_colors.dart';
import '../../../../core/widgets/encore_widgets.dart';
import '../annotation_session.dart';
import '../stamps/stamp_paint.dart';
import '../toolbar_parts.dart';
import 'eraser_glyph.dart';
import 'options_handle.dart';
import 'pen_rack.dart';
import 'rail_layout.dart';
import 'rail_prefs.dart';
import 'shape_glyph.dart';
import 'tool_settings.dart';

/// The annotation rail: a bar floating over the page, upright or flat
/// ([RailPrefs.axis]). From its start: the grip (drag to move, tap for the
/// places it can go),
/// the tools chosen in Customize toolbar (Pens as the [PenRack] of saved
/// pens), any [RailExtra]s ticked there, then undo, redo and
/// More, and last the check that finishes annotating. Tapping the chosen
/// tool or pen again shows its options ([AnnotationSession.tapTool]), as
/// does the [OptionsHandle] [RailLayout] puts beside it.
///
/// Where the rail doesn't fit, what's between the grip and the check
/// scrolls.
///
/// The control whose panel is open carries [anchor], so [RailLayout] can
/// set the panel level with it; with none open, the tool in hand does, for
/// its handle.
class AnnotationRail extends StatelessWidget {
  const AnnotationRail({
    required this.session,
    required this.onDone,
    this.anchor,
    this.scroll,
    this.onDragStart,
    this.onDragUpdate,
    this.onDragEnd,
    super.key,
  });

  final AnnotationSession session;

  /// Finishes annotating.
  final VoidCallback onDone;

  /// Put on the control whose panel is open beside the rail, or else on
  /// the tool in hand.
  final RailAnchorLink? anchor;

  /// Scrolls the tools where the rail doesn't fit.
  final ScrollController? scroll;
  final GestureDragStartCallback? onDragStart;
  final GestureDragUpdateCallback? onDragUpdate;
  final GestureDragEndCallback? onDragEnd;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final s = session;
    final opener = openerOf(s) ?? s.tool;
    // Wrapped whether or not it's the opener: closing the map as the grip
    // is dragged mustn't rebuild the grip and lose the drag.
    Widget anchored(Object of, Widget child) =>
        RailAnchor(link: of == opener ? anchor : null, child: child);
    void toggle({required bool open, required VoidCallback show}) =>
        s.update(() {
          s.closePopovers();
          s.optionsOpen = false;
          if (!open) show();
        });
    final axis = RailPrefs.shared.axis;
    final flat = axis == Axis.horizontal;
    // Across the rail the scroll view has the padding, so it doesn't cut
    // the highlight that runs over it.
    final across = EdgeInsets.symmetric(
      horizontal: flat ? 0 : RailHighlight.reach,
      vertical: flat ? RailHighlight.reach : 0,
    );
    return FrostedPanel(
      radius: 24,
      padding: EdgeInsets.symmetric(
        horizontal: flat ? 4 : 0,
        vertical: flat ? 0 : 4,
      ),
      child: Flex(
        direction: axis,
        mainAxisSize: MainAxisSize.min,
        children: [
          anchored(
            _grip,
            RailGrip(
              tooltip: l10n.annotationRailGrip,
              selected: s.placing,
              onTap: () =>
                  toggle(open: s.placing, show: () => s.placing = true),
              onDragStart: onDragStart,
              onDragUpdate: onDragUpdate,
              onDragEnd: onDragEnd,
            ),
          ),
          Flexible(
            child: SingleChildScrollView(
              controller: scroll,
              scrollDirection: axis,
              padding: across,
              child: Flex(
                direction: axis,
                mainAxisSize: MainAxisSize.min,
                children: [
                  ..._tools(
                    s,
                    opener == AnnotationTool.pencil ? anchor : null,
                    anchored,
                  ),
                  if (RailPrefs.shared.extras.isNotEmpty) ...[
                    const RailDivider(),
                    for (final e in RailPrefs.shared.extras)
                      anchored(e, RailExtraButton(session: s, extra: e)),
                  ],
                  const RailDivider(),
                  // Gray while there's nothing to undo or redo.
                  ListenableBuilder(
                    listenable: Listenable.merge([s, ?s.ink]),
                    builder: (context, _) {
                      final ink = s.ink;
                      // Undo also ends the note being typed.
                      final undo =
                          (ink?.canUndo ?? false) ||
                          s.textEdit != null ||
                          s.cutWaiting;
                      final redo = ink?.canRedo ?? false;
                      return Flex(
                        direction: axis,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          ToolbarButton(
                            icon: TablerIcons.arrow_back_up,
                            directional: true,
                            tooltip: l10n.commonUndo,
                            onTap: undo ? s.undo : null,
                          ),
                          ToolbarButton(
                            icon: TablerIcons.arrow_forward_up,
                            directional: true,
                            tooltip: l10n.commonRedo,
                            onTap: redo ? s.redo : null,
                          ),
                        ],
                      );
                    },
                  ),
                  anchored(
                    _more,
                    ToolbarButton(
                      icon: TablerIcons.dots,
                      tooltip: l10n.annotationMore,
                      selected: s.moreOpen || s.customizing,
                      onTap: () => toggle(
                        open: s.moreOpen || s.customizing,
                        show: () => s.moreOpen = true,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const RailDivider(),
          _DoneButton(onTap: onDone),
        ],
      ),
    );
  }

  /// Stand for the More button and the grip in [openerOf].
  static const _more = #more;
  static const _grip = #grip;

  /// What on the rail opened the panel beside it, as [ToolbarPanels]
  /// picks the panel: a [RailExtra], a tool, [_more] or [_grip]; null
  /// while nothing is open.
  static Object? openerOf(AnnotationSession s) {
    if (s.placing) return _grip;
    if (s.layersOpen) {
      return RailPrefs.shared.extras.contains(RailExtra.layers)
          ? RailExtra.layers
          : _more;
    }
    if (s.customizing || s.moreOpen) return _more;
    if (s.tool == AnnotationTool.stamps && s.inkSelection.isNotEmpty) {
      return s.tool;
    }
    return s.optionsOpen ? s.tool : null;
  }

  /// The chosen tools in order, with the [PenRack] set apart by a
  /// [RailDivider] on each side that has another tool next to it. The
  /// rack puts [penAnchor] on the pen in hand.
  static List<Widget> _tools(
    AnnotationSession s,
    RailAnchorLink? penAnchor,
    Widget Function(Object, Widget) anchored,
  ) {
    final tools = RailPrefs.shared.tools;
    return [
      for (final (i, t) in tools.indexed)
        if (t == AnnotationTool.pencil) ...[
          if (i > 0) const RailDivider(),
          PenRack(session: s, anchor: penAnchor),
          if (i < tools.length - 1) const RailDivider(),
        ] else
          anchored(t, RailToolButton(session: s, tool: t)),
    ];
  }
}

/// A tool on the rail. The Eraser's icon shows how it erases, the Shapes'
/// icon is the shape it draws and the Stamps' icon the stamp it places.
/// The chosen tool is lit, and its tooltip says a second tap opens its
/// options.
class RailToolButton extends StatelessWidget {
  const RailToolButton({required this.session, required this.tool, super.key});

  final AnnotationSession session;
  final AnnotationTool tool;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final chosen = session.tool == tool;
    final name = tool.label(l10n);
    return ToolbarButton(
      icon: tool.icon,
      glyph: switch (tool) {
        // The Eraser shows how it's set to erase.
        AnnotationTool.eraser => (c) => EraserGlyph(
          mode: ToolSettings.shared.erase,
          color: c,
        ),
        // Shapes shows the shape it draws, in its own colors.
        AnnotationTool.shapes => (_) => ShapeGlyph(
          kind: session.shape,
          look: session.shapeLook,
          size: 19.2,
        ),
        // Stamps shows the stamp it places.
        AnnotationTool.stamps => (c) => StampGlyph(id: session.stamp, color: c),
        _ => null,
      },
      tooltip: chosen ? l10n.annotationToolOptions(name) : name,
      selected: chosen,
      optionsOpen: chosen ? session.optionsOpen : null,
      onTap: () => session.tapTool(tool),
    );
  }
}

/// An extra on the rail: Ruler turns the ruler on and off, Layers shows
/// or hides the Layers popover. Each is lit while on (open).
class RailExtraButton extends StatelessWidget {
  const RailExtraButton({
    required this.session,
    required this.extra,
    super.key,
  });

  final AnnotationSession session;
  final RailExtra extra;

  @override
  Widget build(BuildContext context) {
    final s = session;
    return ToolbarButton(
      icon: extra.icon,
      tooltip: extra.label(context.l10n),
      selected: switch (extra) {
        RailExtra.ruler => s.ruler,
        RailExtra.layers => s.layersOpen,
      },
      onTap: switch (extra) {
        RailExtra.ruler => () => s.update(() => s.ruler = !s.ruler),
        RailExtra.layers =>
          s.layersOpen ? () => s.update(s.closePopovers) : s.openLayers,
      },
    );
  }
}

/// The amber check at the end of the rail: finishes annotating.
class _DoneButton extends StatelessWidget {
  const _DoneButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: 40,
    child: Tap(
      onTap: onTap,
      radius: 20,
      color: EncoreColors.amber,
      tooltip: context.l10n.annotationFinish,
      child: const Center(
        child: AppIcon(TablerIcons.check, size: 20, color: EncoreColors.ink),
      ),
    ),
  );
}

/// The rail's handle: drag it to move the rail anywhere, or to an edge to
/// turn it; tap it for a map of the places it can go.
class RailGrip extends StatelessWidget {
  const RailGrip({
    required this.onTap,
    required this.tooltip,
    this.selected = false,
    this.onDragStart,
    this.onDragUpdate,
    this.onDragEnd,
    super.key,
  });

  final VoidCallback onTap;
  final String tooltip;

  /// Its map of places is open.
  final bool selected;
  final GestureDragStartCallback? onDragStart;
  final GestureDragUpdateCallback? onDragUpdate;
  final GestureDragEndCallback? onDragEnd;

  @override
  Widget build(BuildContext context) {
    final flat = RailPrefs.shared.axis == Axis.horizontal;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      // Counted from the press, so the rail keeps under the finger.
      dragStartBehavior: DragStartBehavior.down,
      onPanStart: onDragStart,
      onPanUpdate: onDragUpdate,
      onPanEnd: onDragEnd,
      child: SizedBox(
        width: flat ? 32 : 40,
        height: flat ? 40 : 32,
        child: Tap(
          onTap: onTap,
          radius: 10,
          // The first pen is right beside it: no reaching over it.
          minHit: 0,
          tooltip: tooltip,
          color: selected
              ? EncoreColors.amber.withValues(alpha: 0.16)
              : Colors.transparent,
          child: Center(
            child: AppIcon(
              flat ? TablerIcons.grip_vertical : TablerIcons.grip_horizontal,
              size: 16,
              color: selected ? EncoreColors.amber : EncoreColors.textMuted,
            ),
          ),
        ),
      ),
    );
  }
}

/// Thin rule across the rail, between its groups.
class RailDivider extends StatelessWidget {
  const RailDivider({super.key});

  @override
  Widget build(BuildContext context) {
    final flat = RailPrefs.shared.axis == Axis.horizontal;
    return Container(
      width: flat ? 1 : 26,
      height: flat ? 26 : 1,
      margin: flat
          ? const EdgeInsets.symmetric(horizontal: 6)
          : const EdgeInsets.symmetric(vertical: 6),
      color: EncoreColors.fillActive,
    );
  }
}
