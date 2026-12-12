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
import 'rail_layout.dart';
import 'rail_prefs.dart';
import 'shape_glyph.dart';
import 'tool_settings.dart';

/// The annotation rail: a vertical bar floating over the page. From the
/// top: the grip (drag to move, double-tap to snap to the nearest edge),
/// the tools chosen in Customize toolbar (Pens as the [PenRack] of saved
/// pens), any [RailExtra]s ticked there, then undo, redo and More. Tapping the chosen tool or pen again
/// shows its options ([AnnotationSession.tapTool]).
///
/// The control whose panel is open carries [anchor], so [RailLayout] can
/// set the panel level with it.
class AnnotationRail extends StatelessWidget {
  const AnnotationRail({
    required this.session,
    required this.onGripDoubleTap,
    this.anchor,
    this.onDragStart,
    this.onDragUpdate,
    this.onDragEnd,
    super.key,
  });

  final AnnotationSession session;
  final VoidCallback onGripDoubleTap;

  /// Put on the control whose panel is open beside the rail.
  final RailAnchorLink? anchor;
  final GestureDragStartCallback? onDragStart;
  final GestureDragUpdateCallback? onDragUpdate;
  final GestureDragEndCallback? onDragEnd;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final s = session;
    final opener = _opener(s);
    Widget anchored(Object of, Widget child) => of == opener && anchor != null
        ? RailAnchor(link: anchor!, child: child)
        : child;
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
                final undo = (ink?.canUndo ?? false) || s.textEdit != null;
                final redo = ink?.canRedo ?? false;
                return Column(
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
                onTap: () => s.update(() {
                  final open = s.moreOpen || s.customizing;
                  s.closePopovers();
                  s.optionsOpen = false;
                  s.moreOpen = !open;
                }),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Stands for the More button in [_opener].
  static const _more = #more;

  /// What on the rail opened the panel beside it, as [ToolbarPanels]
  /// picks the panel: a [RailExtra], a tool, or [_more]; null while
  /// nothing is open.
  static Object? _opener(AnnotationSession s) {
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

/// A tool on the rail. The Eraser's icon shows how it erases and the
/// Shapes' icon is the shape it draws. The chosen tool is lit, and its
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
    return ToolbarButton(
      icon: tool.icon,
      // Stamps: a flat sign, as on the stamps panel.
      label: tool.icon == null ? '♭' : null,
      glyph: switch (tool) {
        // The Eraser shows how it's set to erase.
        AnnotationTool.eraser => (c) => EraserGlyph(
          mode: ToolSettings.shared.erase,
          color: c,
        ),
        // Shapes shows the shape it draws.
        AnnotationTool.shapes => (c) => ShapeGlyph(
          kind: session.shape,
          color: c,
          size: 19.2,
        ),
        _ => null,
      },
      tooltip: chosen ? l10n.annotationToolOptions(name) : name,
      selected: chosen,
      hasOptions: chosen,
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
                color: EncoreColors.textMuted,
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
    color: EncoreColors.fillActive,
  );
}
