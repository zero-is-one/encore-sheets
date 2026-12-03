import 'package:material_ui/material_ui.dart';
import 'package:pdfrx/pdfrx.dart';

import '../../../core/sample_data/sample_library.dart';
import '../browse/scores_popover.dart';
import '../browse/setlists_popover.dart';
import '../marks/score_marks.dart';
import '../practice/practice_popover.dart';
import '../practice/practice_tools.dart';
import '../reader_models.dart';
import '../search/search_popover.dart';
import 'import_popover.dart';
import 'reader_tool_popovers.dart';
import 'reader_tools_menu.dart';
import 'score_dropdown.dart';

/// What the toolbar popovers need from the reader.
typedef ReaderPopoverContext = ({
  Score score,
  Setlist? setlist,
  int setlistSlot,
  PdfDocument document,
  int page,
  ScoreMarks marks,
  PracticeTools practice,
});

/// What the toolbar popovers can ask the reader to do.
typedef ReaderPopoverActions = ({
  VoidCallback onDismiss,
  ValueChanged<int> onPickPiece,
  ValueChanged<Score> onEditMetadata,
  ValueChanged<int> onGoTo,
  ValueChanged<ReaderTool> onTool,
  ValueChanged<ReaderTool> onLocked,
  VoidCallback onSettings,
  VoidCallback onSupport,
  ValueChanged<Setlist?> onEditSetlist,
  ValueChanged<Setlist> onShareSetlist,
  ValueChanged<String> onToast,
});

/// Stack children for the open toolbar [pop]: a tap-to-dismiss scrim below
/// the top bar, then the popover itself, anchored under its button.
List<Widget> readerPopoverLayer({
  required ReaderPop pop,
  required ReaderPopoverContext at,
  required ReaderPopoverActions does,
  required double top,
}) {
  final panel = switch (pop) {
    ReaderPop.scores => PositionedDirectional(
      start: 12,
      end: 0,
      top: top,
      child: ScoresPopover(
        current: at.score,
        inSetlist: at.setlist != null,
        top: top,
        onDismiss: does.onDismiss,
        onEditMetadata: does.onEditMetadata,
      ),
    ),
    // Both list popovers open from the bar's start edge, under the
    // Scores and Setlists buttons (whose width depends on their labels).
    ReaderPop.setlists => PositionedDirectional(
      start: 12,
      end: 0,
      top: top,
      child: SetlistsPopover(
        setlist: at.setlist,
        top: top,
        onDismiss: does.onDismiss,
        onEdit: does.onEditSetlist,
        onShare: does.onShareSetlist,
      ),
    ),
    // Spans the screen below the bar (it sizes itself, and reaches down
    // to the keyboard); taps beside it still reach the scrim.
    ReaderPop.search => Positioned.fill(
      top: top,
      bottom: 12,
      child: SearchPopover(
        current: at.score,
        setlist: at.setlist,
        onDismiss: does.onDismiss,
      ),
    ),
    ReaderPop.import => PositionedDirectional(
      start: 12,
      top: top,
      child: ImportPopover(onDismiss: does.onDismiss),
    ),
    // The title dropdown opens under the centered title.
    ReaderPop.info => Positioned(
      left: 0,
      right: 0,
      top: top,
      child: Center(
        child: ScoreDropdown(
          score: at.score,
          setlist: at.setlist,
          setlistSlot: at.setlistSlot,
          onPickPiece: does.onPickPiece,
          onEdit: () => does.onEditMetadata(at.score),
          onDismiss: does.onDismiss,
        ),
      ),
    ),
    ReaderPop.bookmarks => PositionedDirectional(
      end: 96,
      top: top,
      child: BookmarksPopover(
        marks: at.marks,
        document: at.document,
        page: at.page,
        onGoTo: does.onGoTo,
        onToast: does.onToast,
      ),
    ),
    ReaderPop.practice => PositionedDirectional(
      end: 54,
      top: top,
      child: PracticePopover(tools: at.practice),
    ),
    // Full-height side menu over the top bar.
    ReaderPop.tools => PositionedDirectional(
      end: 0,
      top: 0,
      bottom: 0,
      child: ReaderToolsMenu(
        onClose: does.onDismiss,
        onTool: does.onTool,
        onLocked: does.onLocked,
        onSettings: does.onSettings,
        onSupport: does.onSupport,
      ),
    ),
  };
  final sideMenu = pop == ReaderPop.tools;
  return [
    Positioned.fill(
      top: sideMenu ? 0 : top,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: does.onDismiss,
        child: sideMenu ? const ColoredBox(color: Color(0x59000000)) : null,
      ),
    ),
    panel,
  ];
}
