import 'dart:ui' as ui;

import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/sample_data/sample_library.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/widgets/tabler_filled_icons.dart';
import '../practice/practice_tools.dart';
import '../reader_models.dart';
import 'practice_button.dart';
import 'reader_title_block.dart';
import 'toolbar_button.dart';

/// Reader toolbar: scores and setlists (each with search and create), a
/// search of the whole library, and import at the left, the centered title (with the setlist eyebrow and ‹ ›
/// in a setlist), and annotate, bookmarks, practice (see [PracticeButton])
/// and tools at the right. Where a side has room, its main buttons are named
/// on pills; on narrow bars every button is an icon with a tooltip. The
/// button whose popover is open turns amber.
class ReaderTopBar extends StatelessWidget {
  const ReaderTopBar({
    required this.score,
    required this.setlist,
    this.setlistSlot = -1,
    required this.openPop,
    required this.onPop,
    required this.onAnnotate,
    required this.metronome,
    this.tools,
    super.key,
  });

  final Score score;

  /// Drives the Practice button's tempo while it runs.
  final Metronome metronome;

  /// All practice tools, so the Practice button can show a playing track.
  final PracticeTools? tools;

  /// The setlist the score was opened from, if any (see [ReaderTitleBlock]).
  final Setlist? setlist;
  final int setlistSlot;
  final ReaderPop? openPop;
  final ValueChanged<ReaderPop> onPop;
  final VoidCallback onAnnotate;

  @override
  Widget build(BuildContext context) {
    return ClipRect(
      child: BackdropFilter(
        filter: ui.ImageFilter.blur(sigmaX: 24, sigmaY: 24),
        child: Container(
          decoration: BoxDecoration(
            color: EncoreColors.ink.withValues(alpha: 0.9),
            border: Border(bottom: BorderSide(color: EncoreColors.white(0.1))),
            boxShadow: const [
              BoxShadow(
                color: Color(0x40000000),
                blurRadius: 30,
                offset: Offset(0, 8),
              ),
            ],
          ),
          child: SafeArea(
            bottom: false,
            child: SizedBox(
              height: 56,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Row(
                  children: [
                    // Equal sides keep the title centered. 2:3:2 shares the
                    // width so the right side still fits its four buttons on
                    // a portrait tablet and in narrow desktop windows.
                    Expanded(flex: 2, child: _places(context)),
                    // Fills its share (so the sides stay at the edges) and
                    // centers the title within it.
                    Expanded(
                      flex: 3,
                      child: Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 420),
                          child: ReaderTitleBlock(
                            score: score,
                            setlist: setlist,
                            setlistSlot: setlistSlot,
                            openPop: openPop,
                            onPop: onPop,
                          ),
                        ),
                      ),
                    ),
                    Expanded(flex: 2, child: _tools(context)),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Scores and Setlists are places, so they get names first when there's
  /// room. Import is an action: once there's room for it too it shows as a
  /// bare "+ Import", with no fill, so it doesn't read as a third list.
  Widget _places(BuildContext context) {
    final l10n = context.l10n;
    return LayoutBuilder(
      builder: (context, box) {
        // 8px gaps, 8px of slack for glyph advances wider than nominal. The
        // search button is always an icon (40px).
        final places =
            toolbarPillWidth(context, l10n.toolbarScores) +
            8 +
            toolbarPillWidth(context, l10n.toolbarSetlists) +
            8 +
            40 +
            8;
        final labels =
            box.maxWidth >= places + ToolbarDivider.width + 8 + 40 + 8;
        // A named "+ Import" sets itself apart; only the bare icon needs
        // the divider.
        final importLabel =
            box.maxWidth >=
            places + toolbarPillWidth(context, l10n.browseImport) + 8;
        return Row(
          // Four 40px icons and a divider must fit the narrowest bar.
          spacing: labels ? 8 : 2,
          children: [
            ToolbarButton(
              icon: TablerFilledIcons.fileMusic,
              size: 15,
              tooltip: l10n.toolbarScores,
              label: labels ? l10n.toolbarScores : null,
              active: openPop == ReaderPop.scores,
              onTap: () => onPop(ReaderPop.scores),
            ),
            ToolbarButton(
              icon: TablerFilledIcons.playlist,
              tooltip: l10n.toolbarSetlists,
              label: labels ? l10n.toolbarSetlists : null,
              active: openPop == ReaderPop.setlists,
              onTap: () => onPop(ReaderPop.setlists),
            ),
            // Tabler has no filled search glyph: it stays outlined.
            ToolbarButton(
              icon: TablerIcons.search,
              tooltip: l10n.commonSearch,
              active: openPop == ReaderPop.search,
              onTap: () => onPop(ReaderPop.search),
            ),
            if (!importLabel) const ToolbarDivider(),
            ToolbarButton(
              // Named, a bare plus. Alone, a filled square plus, which
              // the divider and tooltip set apart from the lists.
              icon: importLabel
                  ? TablerIcons.plus
                  : TablerIcons.square_rounded_plus_filled,
              tooltip: l10n.browseImport,
              label: importLabel ? l10n.browseImport : null,
              kind: ToolbarKind.action,
              active: openPop == ReaderPop.import,
              onTap: () => onPop(ReaderPop.import),
            ),
          ],
        );
      },
    );
  }

  /// Annotate, Bookmarks, Practice and the tools menu. Annotate and Practice
  /// get names when there's room, bare with no fill or outline; Bookmarks and
  /// the tools menu stay icons.
  Widget _tools(BuildContext context) {
    final l10n = context.l10n;
    return LayoutBuilder(
      builder: (context, box) {
        final need =
            toolbarPillWidth(context, l10n.toolsAnnotate) +
            8 +
            40 +
            8 +
            toolbarPillWidth(context, l10n.toolsGroupPractice) +
            8 +
            40 +
            8;
        final labels = box.maxWidth >= need;
        return Row(
          mainAxisAlignment: MainAxisAlignment.end,
          // Four 40px icons must fit the narrowest bar.
          spacing: labels ? 8 : 2,
          children: [
            ToolbarButton(
              icon: TablerIcons.brush,
              tooltip: l10n.toolsAnnotate,
              label: labels ? l10n.toolsAnnotate : null,
              kind: ToolbarKind.action,
              onTap: onAnnotate,
            ),
            ToolbarButton(
              icon: TablerIcons.bookmark,
              tooltip: l10n.toolbarBookmarks,
              active: openPop == ReaderPop.bookmarks,
              onTap: () => onPop(ReaderPop.bookmarks),
            ),
            PracticeButton(
              metronome: metronome,
              tools: tools,
              label: labels ? l10n.toolsGroupPractice : null,
              active: openPop == ReaderPop.practice,
              onTap: () => onPop(ReaderPop.practice),
            ),
            ToolbarButton(
              icon: TablerIcons.tool,
              tooltip: l10n.commonMore,
              size: 17,
              active: openPop == ReaderPop.tools,
              onTap: () => onPop(ReaderPop.tools),
            ),
          ],
        );
      },
    );
  }
}
