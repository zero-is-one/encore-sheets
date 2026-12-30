import 'dart:math' as math;

import 'package:flutter/gestures.dart' show DragStartBehavior;
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../core/phone.dart';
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
/// scrolls. Lying flat on an upright phone it has two rows instead
/// ([stacks]): the grip, the pens and the check, then the other tools with
/// undo, redo and More.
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

  /// Whether a flat rail has two rows here. Without the pens there's
  /// nothing for the first.
  static bool stacks(BuildContext context) =>
      PhoneScreen.upright(context) &&
      RailPrefs.shared.shows(AnnotationTool.pencil);

  /// Across a rail with one row, its border included.
  static const thickness = 40 + 2 * RailHighlight.reach + 2;

  /// How high a rail with two rows is, and how wide it gets at most.
  static const stackedHeight =
      thickness + 40 + 2 * RailHighlight.reach + _rowGap;
  static const stackedWidth = 400.0;

  /// Between the two rows, with the rows' padding: room for the
  /// [OptionsHandle] of the row farther from the page.
  static const _rowGap = 8.0;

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
    final grip = anchored(
      _grip,
      RailGrip(
        tooltip: l10n.annotationRailGrip,
        selected: s.placing,
        onTap: () => toggle(open: s.placing, show: () => s.placing = true),
        onDragStart: onDragStart,
        onDragUpdate: onDragUpdate,
        onDragEnd: onDragEnd,
      ),
    );
    final extras = [
      for (final e in RailPrefs.shared.extras)
        anchored(e, RailExtraButton(session: s, extra: e)),
    ];
    final more = anchored(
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
    );
    final penAnchor = opener == AnnotationTool.pencil ? anchor : null;
    // Across the rail the scroll view has the padding, so it doesn't cut
    // the highlight that runs over it.
    Widget scrolls(Widget child, {ScrollController? controller}) =>
        SingleChildScrollView(
          controller: controller,
          scrollDirection: axis,
          padding: EdgeInsets.symmetric(
            horizontal: flat ? 0 : RailHighlight.reach,
            vertical: flat ? RailHighlight.reach : 0,
          ),
          child: child,
        );
    final padding = EdgeInsets.symmetric(
      horizontal: flat ? 4 : 0,
      vertical: flat ? 0 : 4,
    );

    if (flat && stacks(context)) {
      return FrostedPanel(
        radius: 24,
        padding: padding,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: stackedWidth),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  grip,
                  Expanded(
                    child: scrolls(
                      PenRack(session: s, anchor: penAnchor),
                      controller: scroll,
                    ),
                  ),
                  const RailDivider(),
                  _DoneButton(onTap: onDone),
                ],
              ),
              const SizedBox(height: _rowGap),
              _SpreadRow(
                scrolls: scrolls,
                groups: [
                  [
                    for (final t in RailPrefs.shared.tools)
                      if (t != AnnotationTool.pencil)
                        anchored(t, RailToolButton(session: s, tool: t)),
                    ...extras,
                  ],
                  [
                    _UndoButton(session: s),
                    _UndoButton(session: s, redo: true),
                    more,
                  ],
                ],
              ),
            ],
          ),
        ),
      );
    }

    return FrostedPanel(
      radius: 24,
      padding: padding,
      child: Flex(
        direction: axis,
        mainAxisSize: MainAxisSize.min,
        children: [
          grip,
          Flexible(
            child: scrolls(
              Flex(
                direction: axis,
                mainAxisSize: MainAxisSize.min,
                children: [
                  ..._tools(s, penAnchor, anchored),
                  if (extras.isNotEmpty) ...[const RailDivider(), ...extras],
                  const RailDivider(),
                  _UndoButton(session: s),
                  _UndoButton(session: s, redo: true),
                  more,
                ],
              ),
              controller: scroll,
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

/// The second row of a rail with two: the [groups] of buttons, a
/// [RailDivider] between them, share the width. Too many to fit scroll.
class _SpreadRow extends StatelessWidget {
  const _SpreadRow({required this.groups, required this.scrolls});

  final List<List<Widget>> groups;

  /// Puts the row in a scroll view.
  final Widget Function(Widget) scrolls;

  /// The narrowest a button gets.
  static const _narrowest = 34.0;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final shown = [
        for (final g in groups)
          if (g.isNotEmpty) g,
      ];
      final count = shown.fold(0, (n, g) => n + g.length);
      final free = box.maxWidth - (shown.length - 1) * RailDivider.extent;
      final width = math.max(_narrowest, free / count);
      return scrolls(
        Row(
          children: [
            for (final (i, g) in shown.indexed) ...[
              if (i > 0) const RailDivider(),
              for (final b in g) SizedBox(width: width, height: 40, child: b),
            ],
          ],
        ),
      );
    },
  );
}

/// Undo, or [redo]: gray while there's nothing to.
class _UndoButton extends StatelessWidget {
  const _UndoButton({required this.session, this.redo = false});

  final AnnotationSession session;
  final bool redo;

  @override
  Widget build(BuildContext context) {
    final s = session;
    final l10n = context.l10n;
    return ListenableBuilder(
      listenable: Listenable.merge([s, ?s.ink]),
      builder: (context, _) {
        final ink = s.ink;
        if (redo) {
          return ToolbarButton(
            icon: TablerIcons.arrow_forward_up,
            directional: true,
            tooltip: l10n.commonRedo,
            onTap: ink?.canRedo ?? false ? s.redo : null,
          );
        }
        // Undo also ends the note being typed.
        final can =
            (ink?.canUndo ?? false) || s.textEdit != null || s.cutWaiting;
        return ToolbarButton(
          icon: TablerIcons.arrow_back_up,
          directional: true,
          tooltip: l10n.commonUndo,
          onTap: can ? s.undo : null,
        );
      },
    );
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

  /// The room it takes along the rail.
  static const extent = 13.0;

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
