import 'package:material_ui/material_ui.dart';

import '../../../core/widgets/floating_card.dart';
import 'pinned_tool.dart';
import 'pinned_tool_card.dart';
import 'practice_tools.dart';

/// The pinned practice tool's card ([PinnedTool]) over the page. Dragged by
/// any part of it; taps beside it reach the page. It keeps clear of the
/// controls: [insets] from each edge.
class PinnedToolLayer extends StatelessWidget {
  const PinnedToolLayer({
    required this.tools,
    required this.insets,
    required this.onOpen,
    this.hidden,
    super.key,
  });

  final PracticeTools tools;
  final EdgeInsets insets;

  /// Opens the whole tool (the Practice popover).
  final ValueChanged<PracticeTool> onOpen;

  /// Hides the card of this tool: the popover is showing it.
  final PracticeTool? hidden;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: PinnedTool.shared,
    builder: (context, _) {
      final pinned = PinnedTool.shared;
      final tool = pinned.tool;
      if (tool == null || tool == hidden) return const SizedBox.expand();
      final ltr = Directionality.of(context) == TextDirection.ltr;
      return FloatingCard(
        place: pinned.place ?? Offset(ltr ? 1 : 0, 0),
        insets: insets,
        onMove: pinned.moveTo,
        child: PinnedToolCard(
          tools: tools,
          tool: tool,
          onOpen: () => onOpen(tool),
          onClose: pinned.close,
        ),
      );
    },
  );
}
