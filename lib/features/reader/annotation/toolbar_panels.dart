import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../widgets/reader_segmented.dart';
import 'annotation_session.dart';
import 'ink/ink_selection_actions.dart';
import 'layers_popover.dart';
import 'pen_editor.dart';
import 'rail/more_menu.dart';
import 'rail/pen_options.dart';
import 'rail/text_options.dart';
import 'rail/tool_settings.dart';
import 'stamps/stamp_actions.dart';
import 'stamps/stamp_strip.dart';
import 'stamps/stamps.dart';
import 'toolbar_parts.dart';

/// What opens beside the annotation rail: the Layers popover, the pen
/// editor, Customize toolbar, the More menu, or the chosen tool's options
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
      builder: (context, _) =>
          _panel(context.l10n, session) ?? const SizedBox.shrink(),
    );
  }

  Widget? _panel(AppLocalizations l10n, AnnotationSession s) {
    if (s.layersOpen) {
      return LayersPopover(
        ink: s.ink,
        onClose: () => s.update(() => s.layersOpen = false),
      );
    }
    if (s.editingPen case final i?) {
      return PenEditor(
        index: i,
        onDone: () => s.update(() => s.editingPen = null),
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
      AnnotationTool.highlighter => HighlighterOptions(
        settings: ToolSettings.shared,
      ),
      AnnotationTool.text => TextOptions(settings: ToolSettings.shared),
      AnnotationTool.eraser => EraserOptions(
        settings: ToolSettings.shared,
        onClearPage: () => s.ink?.setPage(page - 1, const []),
      ),
      AnnotationTool.shapes => _choices(
        [for (final k in ShapeKind.values) k.label(l10n)],
        ShapeKind.values.indexOf(s.shape),
        (i) => s.update(() => s.shape = ShapeKind.values[i]),
        l10n.annotationShapesHint,
      ),
      // Open, the stamps panel docks beside or under the page
      // (StampDockSlot); folded, it's a strip here.
      AnnotationTool.stamps => ListenableBuilder(
        listenable: Listenable.merge([StampPrefs.shared, CustomStamps.shared]),
        builder: (context, _) => StampPrefs.shared.compact
            ? StampStrip(
                session: s,
                onExpand: () => StampPrefs.shared.setCompact(false),
              )
            : const SizedBox.shrink(),
      ),
      AnnotationTool.select => _select(l10n, s),
    };
  }

  Widget _select(AppLocalizations l10n, AnnotationSession s) => _hint(
    s.copied != null
        ? l10n.annotationSelectPrintedCopied
        : s.printed
        ? l10n.annotationSelectPrintedHint
        : s.copiedInk != null
        ? l10n.annotationSelectInkCopied
        : s.inkSelection.isNotEmpty
        ? l10n.annotationSelectInkMoveHint
        : l10n.annotationSelectInkHint,
    bottom: !s.printed && s.inkSelection.isNotEmpty
        ? InkSelectionActions(session: s)
        : null,
    top: SizedBox(
      width: 280,
      child: ReaderSegmented(
        height: 34,
        options: [
          (null, l10n.annotationSelectInk),
          (null, l10n.annotationSelectPrinted),
        ],
        selected: s.printed ? 1 : 0,
        onSelect: (i) => s.update(() {
          s.printed = i == 1;
          s.selection = null;
        }),
      ),
    ),
  );

  /// A row of choices (shapes) with a hint under it.
  Widget _choices(
    List<String> labels,
    int selected,
    ValueChanged<int> onSelect,
    String hint,
  ) => _hint(
    hint,
    top: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 320),
      child: Wrap(
        spacing: 6,
        runSpacing: 6,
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
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 320),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (top != null) ...[top, const SizedBox(height: 8)],
          Text(
            text,
            style: EncoreText.sans(size: 12.5, color: EncoreColors.white(0.8)),
          ),
          if (bottom != null) ...[const SizedBox(height: 8), bottom],
        ],
      ),
    ),
  );
}
