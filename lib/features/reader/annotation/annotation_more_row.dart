import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import 'annotation_session.dart';
import 'drawing_presets.dart';
import 'toolbar_parts.dart';

/// The annotation toolbar's second row: stamps, shapes, text, selection,
/// jump links, ruler, saved pens with + (hold a pen to edit it), clear
/// page, layers and discard.
class AnnotationMoreRow extends StatelessWidget {
  const AnnotationMoreRow({
    required this.session,
    required this.page,
    required this.preset,
    required this.ruler,
    required this.onPreset,
    required this.onRuler,
    required this.onClearPage,
    required this.onDiscard,
    super.key,
  });

  final AnnotationSession session;
  final int page;

  /// The chosen saved pen, if any.
  final int? preset;
  final bool ruler;
  final ValueChanged<int> onPreset;
  final VoidCallback onRuler;
  final VoidCallback onClearPage;
  final VoidCallback onDiscard;

  Widget _tool(AnnotationTool t, IconData icon, String tooltip) =>
      ToolbarButton(
        icon: icon,
        tooltip: tooltip,
        selected: session.tool == t,
        onTap: () => session.choose(t),
      );

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final s = session;
    final layer = AnnotationSession.layers[AnnotationSession.activeLayer];
    return SizedBox(
      height: 48,
      child: Row(
        children: [
          const SizedBox(width: 32),
          // Stamps: a flat sign, as on the stamps panel.
          ToolbarButton(
            label: '♭',
            tooltip: l10n.annotationToolStamps,
            selected: s.tool == AnnotationTool.stamps,
            onTap: () => s.choose(AnnotationTool.stamps),
          ),
          _tool(
            AnnotationTool.shapes,
            TablerIcons.vector_spline,
            l10n.annotationToolShapes,
          ),
          _tool(
            AnnotationTool.text,
            TablerIcons.cursor_text,
            l10n.annotationToolText,
          ),
          _tool(
            AnnotationTool.select,
            TablerIcons.marquee_2,
            l10n.annotationToolSelect,
          ),
          _tool(AnnotationTool.link, TablerIcons.link, l10n.annotationToolLink),
          ToolbarButton(
            icon: TablerIcons.ruler_2,
            tooltip: l10n.annotationRuler,
            selected: ruler,
            onTap: onRuler,
          ),
          const ToolbarDivider(),
          for (final (i, p) in AnnotationSession.presets.indexed)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2),
              child: Tooltip(
                message: l10n.penHoldToEdit(p.name),
                child: PresetSwatch(
                  preset: p,
                  selected: preset == i,
                  onTap: () => onPreset(i),
                  onLongPress: () => s.update(() => s.editingPen = i),
                ),
              ),
            ),
          ToolbarButton(
            icon: TablerIcons.plus,
            tooltip: l10n.penNew,
            color: EncoreColors.amber,
            onTap: () => s.update(() => s.editingPen = -1),
          ),
          const ToolbarDivider(),
          const Spacer(),
          ToolbarButton(
            icon: TablerIcons.trash,
            tooltip: l10n.annotationClearPage,
            onTap: onClearPage,
          ),
          ToolbarButton(
            icon: TablerIcons.stack_2,
            tooltip: l10n.layersTooltip(page, layer.name),
            selected: s.layersOpen,
            onTap: () => s.update(() {
              s.layersOpen = !s.layersOpen;
              s.editingPen = null;
            }),
          ),
          ToolbarButton(
            icon: TablerIcons.x,
            tooltip: l10n.annotationDiscardChanges,
            onTap: onDiscard,
          ),
          const SizedBox(width: 32),
        ],
      ),
    );
  }
}
