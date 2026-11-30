import 'package:material_ui/material_ui.dart';

import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../widgets/reader_segmented.dart';
import 'annotation_session.dart';
import 'ink/ink_selection_actions.dart';
import 'layers_popover.dart';
import 'pen_editor.dart';
import 'toolbar_parts.dart';

/// What opens under the annotation toolbar: the Layers popover, the pen
/// editor, or a hint for the tool in use (Select's Ink / Printed music
/// switch, the steps of placing a jump link).
class ToolbarPanels extends StatelessWidget {
  const ToolbarPanels({required this.session, super.key});

  final AnnotationSession session;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: session,
      builder: (context, _) {
        final s = session;
        final Widget? panel;
        if (s.layersOpen) {
          panel = LayersPopover(
            ink: s.ink,
            onClose: () => s.update(() => s.layersOpen = false),
          );
        } else if (s.editingPen case final i?) {
          panel = PenEditor(
            index: i,
            onDone: () => s.update(() => s.editingPen = null),
          );
        } else if (s.tool == AnnotationTool.shapes) {
          panel = _choices(
            [for (final k in ShapeKind.values) k.label],
            ShapeKind.values.indexOf(s.shape),
            (i) => s.update(() => s.shape = ShapeKind.values[i]),
            'Drag on the page to draw it.',
          );
        } else if (s.tool == AnnotationTool.stamps) {
          panel = _choices(
            stampSymbols,
            stampSymbols.indexOf(s.stamp),
            (i) => s.update(() => s.stamp = stampSymbols[i]),
            'Tap the page to place it.',
          );
        } else if (s.tool == AnnotationTool.text) {
          panel = _hint('Tap where the text goes.');
        } else if (s.tool == AnnotationTool.select) {
          panel = _hint(
            s.copied != null
                ? 'Copied. Turn to any page and tap where to paste.'
                : s.printed
                ? 'Draw a box over the printed music to copy it.'
                : s.copiedInk != null
                ? 'Copied. Tap where to paste it (any page).'
                : s.inkSelection.isNotEmpty
                ? 'Drag the selection to move it.'
                : 'Draw a box around ink to select it.',
            bottom: !s.printed && s.inkSelection.isNotEmpty
                ? InkSelectionActions(session: s)
                : null,
            top: SizedBox(
              width: 280,
              child: ReaderSegmented(
                height: 34,
                options: const [(null, 'Ink'), (null, 'Printed music')],
                selected: s.printed ? 1 : 0,
                onSelect: (i) => s.update(() {
                  s.printed = i == 1;
                  s.selection = null;
                }),
              ),
            ),
          );
        } else if (s.tool == AnnotationTool.link) {
          panel = _hint(
            s.linkStart == null
                ? 'Tap the D.S., D.C. or coda sign to start a jump.'
                : 'Now turn to where it jumps (arrow keys or ‹ › on the '
                      'pill) and tap where to land.',
          );
        } else {
          panel = null;
        }
        if (panel == null) return const SizedBox.shrink();
        return Padding(padding: const EdgeInsets.only(top: 8), child: panel);
      },
    );
  }

  /// A row of choices (shapes, stamps) with a hint under it.
  Widget _choices(
    List<String> labels,
    int selected,
    ValueChanged<int> onSelect,
    String hint,
  ) => _hint(
    hint,
    top: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 520),
      child: Wrap(
        spacing: 6,
        runSpacing: 6,
        alignment: WrapAlignment.center,
        children: [
          for (final (i, l) in labels.indexed)
            ToolbarPill(
              label: l,
              primary: i == selected,
              onTap: () => onSelect(i),
            ),
        ],
      ),
    ),
  );

  Widget _hint(String text, {Widget? top, Widget? bottom}) => FrostedPanel(
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (top != null) ...[top, const SizedBox(height: 8)],
        Text(
          text,
          style: EncoreText.sans(size: 12.5, color: EncoreColors.white(0.8)),
        ),
        if (bottom != null) ...[const SizedBox(height: 8), bottom],
      ],
    ),
  );
}
