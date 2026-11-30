import 'package:material_ui/material_ui.dart';

import '../../../core/sample_data/sample_library.dart';
import '../../library/widgets/library_menus.dart';
import '../reader_models.dart';
import 'audio_popover.dart';
import 'library_popover.dart';
import 'reader_tool_popovers.dart';
import 'scores_popover.dart';
import 'setlist_popover.dart';

/// Stack children for the open toolbar [pop]: a tap-to-dismiss scrim below
/// the top bar, then the popover itself, anchored under its button.
List<Widget> readerPopoverLayer({
  required ReaderPop pop,
  required Score score,
  required double top,
  required VoidCallback onDismiss,
  required ValueChanged<int> onGoTo,
  required VoidCallback onAnnotate,
  required VoidCallback onDisplay,
  required VoidCallback onSettings,
}) {
  final panel = switch (pop) {
    ReaderPop.scores => Positioned(
      left: 12,
      top: top,
      child: ScoresPopover(current: score, top: top, onDismiss: onDismiss),
    ),
    ReaderPop.library => Positioned(
      left: 12,
      top: top,
      child: const LibraryPopover(),
    ),
    // Under the import button: 12 + two 40px buttons + two 4px gaps.
    ReaderPop.import => Positioned(
      left: 100,
      top: top,
      child: ImportMenu(onPick: onDismiss),
    ),
    ReaderPop.setlist => Positioned(
      left: 0,
      right: 0,
      top: top,
      child: const Center(child: SetlistPopover()),
    ),
    ReaderPop.bookmarks => Positioned(
      right: 96,
      top: top,
      child: BookmarksPopover(onGoTo: onGoTo),
    ),
    ReaderPop.audio => Positioned(
      right: 54,
      top: top,
      child: const AudioPopover(),
    ),
    ReaderPop.tools => Positioned(
      right: 12,
      top: top,
      child: ToolsPopover(
        onAnnotate: onAnnotate,
        onDisplay: onDisplay,
        onSettings: onSettings,
      ),
    ),
  };
  return [
    Positioned.fill(
      top: top,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onDismiss,
      ),
    ),
    panel,
  ];
}
