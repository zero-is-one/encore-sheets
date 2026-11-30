import 'package:material_ui/material_ui.dart';

import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../widgets/reader_segmented.dart';
import 'annotation_session.dart';
import 'layers_popover.dart';
import 'pen_editor.dart';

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
            onClose: () => s.update(() => s.layersOpen = false),
          );
        } else if (s.editingPen case final i?) {
          panel = PenEditor(
            index: i,
            onDone: () => s.update(() => s.editingPen = null),
          );
        } else if (s.tool == AnnotationTool.select) {
          panel = _hint(
            s.copied != null
                ? 'Copied. Turn to any page and tap where to paste.'
                : s.printed
                ? 'Draw a box over the printed music to copy it.'
                : 'Draw a box around ink to select it.',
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

  Widget _hint(String text, {Widget? top}) => FrostedPanel(
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (top != null) ...[top, const SizedBox(height: 8)],
        Text(
          text,
          style: EncoreText.sans(size: 12.5, color: EncoreColors.white(0.8)),
        ),
      ],
    ),
  );
}
