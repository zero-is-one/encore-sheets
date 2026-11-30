import 'package:material_ui/material_ui.dart';

import '../../../core/sample_data/sample_library.dart';
import '../browse/scores_popover.dart';
import '../browse/setlists_popover.dart';
import '../practice/practice_popover.dart';
import '../practice/practice_tools.dart';
import '../reader_models.dart';
import 'reader_tool_popovers.dart';
import 'reader_tools_menu.dart';
import 'score_dropdown.dart';

/// Stack children for the open toolbar [pop]: a tap-to-dismiss scrim below
/// the top bar, then the popover itself, anchored under its button.
List<Widget> readerPopoverLayer({
  required ReaderPop pop,
  required Score score,
  required Setlist? setlist,
  required PracticeTools practice,
  required double top,
  required VoidCallback onDismiss,
  required VoidCallback onInfo,
  required ValueChanged<int> onGoTo,
  required VoidCallback onAnnotate,
  required VoidCallback onDisplay,
  required VoidCallback onSettings,
  required VoidCallback onSupport,
  required VoidCallback onInsights,
}) {
  final panel = switch (pop) {
    ReaderPop.scores => Positioned(
      left: 12,
      right: 0,
      top: top,
      child: ScoresPopover(current: score, top: top, onDismiss: onDismiss),
    ),
    // Both list popovers open from the bar's left edge, under the
    // Scores and Setlists buttons (whose width depends on their labels).
    ReaderPop.setlists => Positioned(
      left: 12,
      right: 0,
      top: top,
      child: SetlistsPopover(setlist: setlist, top: top, onDismiss: onDismiss),
    ),
    // The title dropdown opens under the centered title.
    ReaderPop.info => Positioned(
      left: 0,
      right: 0,
      top: top,
      child: Center(
        child: ScoreDropdown(
          score: score,
          setlist: setlist,
          onInfo: onInfo,
          onDismiss: onDismiss,
        ),
      ),
    ),
    ReaderPop.bookmarks => Positioned(
      right: 96,
      top: top,
      child: BookmarksPopover(onGoTo: onGoTo),
    ),
    ReaderPop.practice => Positioned(
      right: 54,
      top: top,
      child: PracticePopover(tools: practice),
    ),
    // Full-height side menu over the top bar.
    ReaderPop.tools => Positioned(
      right: 0,
      top: 0,
      bottom: 0,
      child: ReaderToolsMenu(
        onClose: onDismiss,
        onAnnotate: onAnnotate,
        onDisplay: onDisplay,
        onSettings: onSettings,
        onSupport: onSupport,
        onInsights: onInsights,
      ),
    ),
  };
  final sideMenu = pop == ReaderPop.tools;
  return [
    Positioned.fill(
      top: sideMenu ? 0 : top,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onDismiss,
        child: sideMenu ? const ColoredBox(color: Color(0x59000000)) : null,
      ),
    ),
    panel,
  ];
}
