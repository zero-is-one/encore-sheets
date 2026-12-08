import 'package:material_ui/material_ui.dart';

import 'annotation_session.dart';
import 'layers_popover.dart';
import 'rail/eraser_options.dart';
import 'rail/more_menu.dart';
import 'rail/pen_options.dart';
import 'rail/select_options.dart';
import 'rail/shape_options.dart';
import 'rail/text_options.dart';
import 'rail/tool_settings.dart';
import 'stamps/stamp_actions.dart';
import 'stamps/stamp_card.dart';

/// What opens beside the annotation rail: the Layers popover, Customize
/// toolbar, the More menu, or the chosen tool's (or pen's) options
/// (tap the chosen tool again to show or hide them).
class ToolbarPanels extends StatelessWidget {
  const ToolbarPanels({required this.session, required this.page, super.key});

  final AnnotationSession session;

  /// 1-based page being annotated.
  final int page;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([session, ToolSettings.shared]),
      builder: (context, _) => _panel(session) ?? const SizedBox.shrink(),
    );
  }

  Widget? _panel(AnnotationSession s) {
    if (s.layersOpen) {
      return LayersPopover(
        ink: s.ink,
        onClose: () => s.update(() => s.layersOpen = false),
      );
    }
    if (s.customizing) return CustomizeRail(session: s);
    if (s.moreOpen) return MoreMenu(session: s, page: page);
    // Stamps chosen in the selection keep their actions showing.
    if (s.tool == AnnotationTool.stamps && s.inkSelection.isNotEmpty) {
      if (s.ink case final ink?) {
        return ListenableBuilder(
          listenable: ink,
          builder: (context, _) => StampActions(session: s),
        );
      }
    }
    if (!s.optionsOpen) return null;
    return switch (s.tool) {
      AnnotationTool.pencil => PenOptions(session: s),
      // While a note is typed, its format bar floats above it.
      AnnotationTool.text =>
        s.textEdit != null ? null : TextOptions(session: s),
      AnnotationTool.eraser => EraserOptions(
        settings: ToolSettings.shared,
        onClearPage: () => s.ink?.setPage(page - 1, const []),
        onPicked: () => s.update(() => s.optionsOpen = false),
      ),
      AnnotationTool.shapes => ShapeOptions(session: s),
      AnnotationTool.stamps => StampCard(session: s),
      AnnotationTool.select => SelectOptions(session: s),
    };
  }
}
