import 'package:material_ui/material_ui.dart';

import '../../../core/sample_data/sample_library.dart';
import '../reader_models.dart';
import 'audio_popover.dart';
import 'reader_tool_popovers.dart';
import 'reader_tools_menu.dart';
import 'score_info_popover.dart';
import 'scores_popover.dart';
import 'setlist_popover.dart';
import 'setlists_popover.dart';

/// Stack children for the open toolbar [pop]: a tap-to-dismiss scrim below
/// the top bar, then the popover itself, anchored under its button.
List<Widget> readerPopoverLayer({
  required ReaderPop pop,
  required Score score,
  required Setlist? setlist,
  required double top,
  required VoidCallback onDismiss,
  required VoidCallback onOpenSetlists,
  required ValueChanged<int> onGoTo,
  required VoidCallback onAnnotate,
  required VoidCallback onDisplay,
  required VoidCallback onSettings,
}) {
  final panel = switch (pop) {
    ReaderPop.scores => Positioned(
      left: 12,
      right: 0,
      top: top,
      child: ScoresPopover(current: score, top: top, onDismiss: onDismiss),
    ),
    // Under the Setlists button (12 + 40 + 4).
    ReaderPop.setlists => Positioned(
      left: 56,
      right: 0,
      top: top,
      child: SetlistsPopover(setlist: setlist, top: top, onDismiss: onDismiss),
    ),
    // The open setlist and score info open under the centered title.
    ReaderPop.setlist => Positioned(
      left: 0,
      right: 0,
      top: top,
      child: Center(
        child: setlist == null
            ? const SizedBox.shrink()
            : SetlistPopover(
                setlist: setlist,
                current: score,
                onSwitch: onOpenSetlists,
              ),
      ),
    ),
    ReaderPop.info => Positioned(
      left: 0,
      right: 0,
      top: top,
      child: Center(
        child: ScoreInfoPopover(score: score, onDismiss: onDismiss),
      ),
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
