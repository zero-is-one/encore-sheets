import 'dart:math' as math;

import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/sample_data/sample_library.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/window_mode.dart';
import '../practice/practice_tools.dart';
import '../reader_models.dart';
import '../settings/restrictions.dart';
import 'drag_open_group.dart';
import 'practice_button.dart';
import 'reader_title_block.dart';
import 'top_bar_button.dart';

/// Reader toolbar: Scores, Setlists, Search and Import at the left, the
/// centered title (with the setlist eyebrow and ‹ › in a setlist), and
/// Annotate, Bookmarks, Practice (see [PracticeButton]) and the tools menu
/// at the right.
///
/// All eight buttons are icons without names, the same size, and look the
/// same in portrait and landscape ([TopBarButton]). The button whose popover
/// is open turns amber, with a line under it. Sliding a finger across the
/// library buttons opens each one's popover in turn.
/// Too narrow for four icons a side ([folds]), Search and Import move into
/// the More menu.
///
/// With no [score] (an empty library) the title is left out and every
/// button but Import is dimmed and does nothing.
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
    this.above,
    this.importKey,
    super.key,
  });

  final Score? score;

  /// Given to the Import button, so the empty reader can point at it.
  final Key? importKey;

  /// Shown above the buttons, inside the bar (the tab bar).
  final Widget? above;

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

  /// The least share of the bar's width each side gets; the title has the
  /// rest.
  static const _sideShare = 5 / 14;
  static const _padding = 12.0;

  /// How wide each button is, and in a bar too narrow for that.
  static const _buttonWidth = 48.0;
  static const _narrowWidth = 44.0;

  /// Space between the title and the buttons on each side, and in a bar with
  /// narrow buttons, where the title needs the room.
  static const _titleGap = 16.0;
  static const _narrowTitleGap = 8.0;

  /// Below this share of width a side can't hold four buttons (plus slack):
  /// Search and Import fold into the More menu.
  static const _fourButtons = 4 * _narrowWidth + 4;

  /// Whether a bar [width] px wide (inside its padding) folds Search and
  /// Import into the More menu.
  static bool _foldsAt(double width) => width * _sideShare < _fourButtons;

  /// Whether the top bar on this screen folds Search and Import into the
  /// More menu (a narrow window, or a phone-sized portrait).
  static bool folds(BuildContext context) {
    final padding = MediaQuery.paddingOf(context);
    return _foldsAt(
      MediaQuery.sizeOf(context).width - padding.horizontal - 2 * _padding,
    );
  }

  @override
  Widget build(BuildContext context) {
    // A near-solid fill and no backdrop blur: a blur reruns every frame the
    // page moves under the bar (scrolling, autoscroll, pinch, pan).
    return ClipRect(
      child: RepaintBoundary(
        child: Container(
          decoration: BoxDecoration(
            color: EncoreColors.ink.withValues(alpha: 0.96),
            border: Border(bottom: BorderSide(color: EncoreColors.border)),
            boxShadow: const [
              BoxShadow(
                color: EncoreColors.shadowSoft,
                blurRadius: 30,
                offset: Offset(0, 8),
              ),
            ],
          ),
          child: SafeArea(
            bottom: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ?above,
                SizedBox(
                  height: 56,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: _padding),
                    child: LayoutBuilder(
                      builder: (context, box) {
                        final narrow =
                            box.maxWidth * _sideShare < 4 * _buttonWidth;
                        final width = narrow
                            // Never folded without a score: all eight fit.
                            ? math.min(_narrowWidth, box.maxWidth / 8)
                            : _buttonWidth;
                        // The empty library keeps Import: it points there.
                        final fold = score != null && _foldsAt(box.maxWidth);
                        return Row(
                          children: [
                            // Sliding across these opens each one's menu.
                            DragOpenGroup<ReaderPop>(
                              open: openPop,
                              // Sliding past a locked Import isn't asking
                              // for it: only a tap asks for the passcode.
                              onToggle: (pop) {
                                if (pop != ReaderPop.import ||
                                    !Restrictions.shared.locksTool(
                                      LockedTool.import,
                                    )) {
                                  onPop(pop);
                                }
                              },
                              child: _side(_places(context, width, fold: fold)),
                            ),
                            // The title is centered in what's left.
                            Expanded(
                              child: Padding(
                                padding: EdgeInsets.symmetric(
                                  horizontal: narrow
                                      ? _narrowTitleGap
                                      : _titleGap,
                                ),
                                child: Center(
                                  child: ConstrainedBox(
                                    constraints: const BoxConstraints(
                                      maxWidth: 420,
                                    ),
                                    child: switch (score) {
                                      final score? => ReaderTitleBlock(
                                        score: score,
                                        setlist: setlist,
                                        setlistSlot: setlistSlot,
                                        openPop: openPop,
                                        onPop: onPop,
                                      ),
                                      null => const SizedBox.shrink(),
                                    },
                                  ),
                                ),
                              ),
                            ),
                            _side(_tools(context, width)),
                          ],
                        );
                      },
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// [button] as it shows without a score: dimmed and inert.
  Widget _needsScore(Widget button) => score == null
      ? IgnorePointer(child: Opacity(opacity: 0.3, child: button))
      : button;

  Widget _side(List<Widget> buttons) =>
      Row(mainAxisSize: MainAxisSize.min, children: buttons);

  /// A button that opens [pop].
  Widget _button(IconData icon, String name, double width, ReaderPop pop) =>
      TopBarIcon(
        icon: icon,
        tooltip: name,
        width: width,
        active: openPop == pop,
        onTap: () => onPop(pop),
      );

  /// The library: Scores, Setlists, Search and Import, all alike. When the
  /// bar is too narrow ([fold]), Search and Import live in the More menu.
  List<Widget> _places(
    BuildContext context,
    double width, {
    required bool fold,
  }) {
    final l10n = context.l10n;
    Widget button(IconData icon, String name, ReaderPop pop) =>
        DragOpenTarget<ReaderPop>(
          value: pop,
          child: _button(icon, name, width, pop),
        );
    return [
      for (final b in [
        button(TablerIcons.file_music, l10n.toolbarScores, ReaderPop.scores),
        button(TablerIcons.playlist, l10n.toolbarSetlists, ReaderPop.setlists),
        if (!fold)
          button(TablerIcons.search, l10n.commonSearch, ReaderPop.search),
      ])
        _needsScore(b),
      // A score window doesn't import: that's the main app's.
      if (!WindowMode.scoreWindow && !fold)
        KeyedSubtree(
          key: importKey,
          child: button(
            TablerIcons.music_plus,
            l10n.browseImport,
            ReaderPop.import,
          ),
        ),
    ];
  }

  /// This score: Annotate, Bookmarks, Practice and the tools menu.
  List<Widget> _tools(BuildContext context, double width) {
    final l10n = context.l10n;
    final buttons = [
      // A score window shows the markings but doesn't edit them.
      if (!WindowMode.scoreWindow)
        TopBarIcon(
          icon: TablerIcons.brush,
          tooltip: l10n.toolsAnnotate,
          width: width,
          onTap: onAnnotate,
        ),
      _button(
        TablerIcons.bookmark,
        l10n.toolbarBookmarks,
        width,
        ReaderPop.bookmarks,
      ),
      PracticeButton(
        metronome: metronome,
        tools: tools,
        width: width,
        active: openPop == ReaderPop.practice,
        onTap: () => onPop(ReaderPop.practice),
      ),
      _button(TablerIcons.tools, l10n.commonMore, width, ReaderPop.tools),
    ];
    return [for (final b in buttons) _needsScore(b)];
  }
}
