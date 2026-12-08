import 'package:flutter/gestures.dart' show DragStartBehavior;
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../core/theme/encore_colors.dart';
import '../../../../core/widgets/encore_widgets.dart';
import '../annotation_session.dart';
import '../toolbar_parts.dart';
import 'eraser_glyph.dart';
import 'pen_rack.dart';
import 'rail_prefs.dart';
import 'shape_glyph.dart';
import 'tool_settings.dart';

/// The annotation rail: a vertical bar floating over the page. From the
/// top: the grip (drag to move, double-tap to snap to the nearest edge),
/// the tools chosen in Customize toolbar (Pens as the [PenRack] of saved
/// pens), any [RailExtra]s ticked there, then undo, redo and More. Tapping the chosen tool or pen again
/// shows its options ([AnnotationSession.tapTool]).
class AnnotationRail extends StatelessWidget {
  const AnnotationRail({
    required this.session,
    required this.onGripDoubleTap,
    this.onDragStart,
    this.onDragUpdate,
    this.onDragEnd,
    super.key,
  });

  final AnnotationSession session;
  final VoidCallback onGripDoubleTap;
  final GestureDragStartCallback? onDragStart;
  final GestureDragUpdateCallback? onDragUpdate;
  final GestureDragEndCallback? onDragEnd;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final s = session;
    return FrostedPanel(
      radius: 24,
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            RailGrip(
              tooltip: l10n.annotationRailGrip,
              onDoubleTap: onGripDoubleTap,
              onDragStart: onDragStart,
              onDragUpdate: onDragUpdate,
              onDragEnd: onDragEnd,
            ),
            ..._tools(s),
            if (RailPrefs.shared.extras.isNotEmpty) ...[
              const RailDivider(),
              for (final e in RailPrefs.shared.extras)
                RailExtraButton(session: s, extra: e),
            ],
            const RailDivider(),
            ToolbarButton(
              icon: TablerIcons.arrow_back_up,
              directional: true,
              tooltip: l10n.commonUndo,
              onTap: s.undo,
            ),
            ToolbarButton(
              icon: TablerIcons.arrow_forward_up,
              directional: true,
              tooltip: l10n.commonRedo,
              onTap: s.redo,
            ),
            ToolbarButton(
              icon: TablerIcons.dots,
              tooltip: l10n.annotationMore,
              selected: s.moreOpen || s.customizing,
              onTap: () => s.update(() {
                final open = s.moreOpen || s.customizing;
                s.closePopovers();
                s.optionsOpen = false;
                s.moreOpen = !open;
              }),
            ),
          ],
        ),
      ),
    );
  }

  /// The chosen tools in order, with the [PenRack] set apart by a
  /// [RailDivider] on each side that has another tool next to it.
  static List<Widget> _tools(AnnotationSession s) {
    final tools = RailPrefs.shared.tools;
    return [
      for (final (i, t) in tools.indexed)
        if (t == AnnotationTool.pencil) ...[
          if (i > 0) const RailDivider(),
          PenRack(session: s),
          if (i < tools.length - 1) const RailDivider(),
        ] else
          RailToolButton(session: s, tool: t),
    ];
  }
}

/// A tool on the rail. The chosen one is lit, with a dot in the ink color
/// for Text and a small drawing of the chosen shape for Shapes, and its
/// tooltip says a second tap opens its options.
class RailToolButton extends StatelessWidget {
  const RailToolButton({required this.session, required this.tool, super.key});

  final AnnotationSession session;
  final AnnotationTool tool;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final chosen = session.tool == tool;
    final name = tool.label(l10n);
    final button = ToolbarButton(
      icon: tool.icon,
      // Stamps: a flat sign, as on the stamps panel.
      label: tool.icon == null ? '♭' : null,
      // The Eraser shows how it's set to erase.
      glyph: tool == AnnotationTool.eraser
          ? (c) => EraserGlyph(mode: ToolSettings.shared.erase, color: c)
          : null,
      tooltip: chosen ? l10n.annotationToolOptions(name) : name,
      selected: chosen,
      onTap: () => session.tapTool(tool),
    );
    if (!chosen ||
        (tool != AnnotationTool.text && tool != AnnotationTool.shapes)) {
      return button;
    }
    final (Widget badge, double inset) = tool == AnnotationTool.text
        // Text: a dot in its ink color.
        ? (
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: ToolSettings.shared.textColor,
                border: Border.all(color: Colors.white, width: 1),
              ),
            ),
            5.0,
          )
        // Shapes: a small drawing of the shape it draws.
        : (
            Container(
              width: 13,
              height: 13,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: EncoreColors.ink,
                borderRadius: BorderRadius.circular(3),
                border: Border.all(color: EncoreColors.amber, width: 0.8),
              ),
              child: ShapeGlyph(
                kind: session.shape,
                color: EncoreColors.amber,
                size: 11,
              ),
            ),
            2.0,
          );
    return Stack(
      children: [
        button,
        Positioned(
          right: inset,
          bottom: inset,
          child: IgnorePointer(child: badge),
        ),
      ],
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
      onTap: () => s.update(switch (extra) {
        RailExtra.ruler => () => s.ruler = !s.ruler,
        RailExtra.layers => () {
          final open = s.layersOpen;
          s.closePopovers();
          s.optionsOpen = false;
          s.layersOpen = !open;
        },
      }),
    );
  }
}

/// The rail's handle: drag it to move the rail anywhere; double-tap it to
/// slide the rail to the nearest edge.
class RailGrip extends StatelessWidget {
  const RailGrip({
    required this.onDoubleTap,
    required this.tooltip,
    this.onDragStart,
    this.onDragUpdate,
    this.onDragEnd,
    super.key,
  });

  final VoidCallback onDoubleTap;
  final String tooltip;
  final GestureDragStartCallback? onDragStart;
  final GestureDragUpdateCallback? onDragUpdate;
  final GestureDragEndCallback? onDragEnd;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: MouseRegion(
        cursor: SystemMouseCursors.grab,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onDoubleTap: onDoubleTap,
          // Counted from the press, so the rail keeps under the finger.
          dragStartBehavior: DragStartBehavior.down,
          onPanStart: onDragStart,
          onPanUpdate: onDragUpdate,
          onPanEnd: onDragEnd,
          child: SizedBox(
            width: 40,
            height: 32,
            child: Center(
              child: AppIcon(
                TablerIcons.grip_horizontal,
                size: 16,
                color: EncoreColors.white(0.45),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Thin horizontal rule between rail groups.
class RailDivider extends StatelessWidget {
  const RailDivider({super.key});

  @override
  Widget build(BuildContext context) => Container(
    width: 26,
    height: 1,
    margin: const EdgeInsets.symmetric(vertical: 6),
    color: EncoreColors.white(0.1),
  );
}
