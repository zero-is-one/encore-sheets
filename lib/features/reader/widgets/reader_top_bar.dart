import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/sample_data/sample_library.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/widgets/top_bar_icons.dart';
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
/// Too narrow for four icons a side beside a title ([stacks]), the title has
/// a line of its own above the buttons.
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

  /// Below this share of width a side can't hold four buttons (plus slack)
  /// and leave the title room.
  static const _fourButtons = 4 * _narrowWidth + 4;

  /// Stacked, the row of eight buttons under the title, and the padding at
  /// its ends.
  static const _stackedRow = 52.0;
  static const _stackedPadding = 4.0;

  /// Whether the title has its own line above the buttons on this screen (a
  /// narrow window, or a phone held upright).
  static bool stacks(BuildContext context) {
    final padding = MediaQuery.paddingOf(context);
    final width =
        MediaQuery.sizeOf(context).width - padding.horizontal - 2 * _padding;
    return width * _sideShare < _fourButtons;
  }

  /// How high the bar with a score is on this screen, without the tab bar
  /// and the safe area above it.
  static double heightIn(BuildContext context) => stacks(context)
      ? ReaderTitleBlock.lineHeightIn(context) + _stackedRow
      : TopBarButton.height;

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
                if (stacks(context)) ..._stacked(context) else _oneRow(),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// The title between the library's buttons and the score's.
  Widget _oneRow() => SizedBox(
    height: TopBarButton.height,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: _padding),
      child: LayoutBuilder(
        builder: (context, box) {
          final narrow = box.maxWidth * _sideShare < 4 * _buttonWidth;
          final width = narrow ? _narrowWidth : _buttonWidth;
          return Row(
            children: [
              _library(context, width),
              // The title is centered in what's left.
              Expanded(
                child: Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: narrow ? _narrowTitleGap : _titleGap,
                  ),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 420),
                      child: _title(),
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
  );

  /// The title on a line of its own, then all eight buttons, a thin line
  /// between the library's and the score's. Without a score there's only
  /// the row of buttons, as high as a bar with one row.
  List<Widget> _stacked(BuildContext context) => [
    if (score != null)
      SizedBox(
        height: ReaderTitleBlock.lineHeightIn(context),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: _padding),
          child: Center(child: _title(ownLine: true)),
        ),
      ),
    SizedBox(
      height: score == null ? TopBarButton.height : _stackedRow,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: _stackedPadding),
        child: LayoutBuilder(
          builder: (context, box) {
            // The divider keeps a pixel between eight that just fit.
            final width = math.min(_buttonWidth, (box.maxWidth - 1) / 8);
            return Row(
              children: [
                _library(context, width),
                Expanded(
                  child: Center(
                    child: SizedBox(
                      width: 1,
                      height: 20,
                      child: ColoredBox(color: EncoreColors.border),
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
  ];

  Widget _title({bool ownLine = false}) => switch (score) {
    final score? => ReaderTitleBlock(
      score: score,
      setlist: setlist,
      setlistSlot: setlistSlot,
      openPop: openPop,
      onPop: onPop,
      ownLine: ownLine,
    ),
    null => const SizedBox.shrink(),
  };

  /// The library's buttons. Sliding across them opens each one's menu.
  Widget _library(BuildContext context, double width) =>
      DragOpenGroup<ReaderPop>(
        open: openPop,
        // Sliding past a locked Import isn't asking for it: only a tap asks
        // for the passcode.
        onToggle: (pop) {
          if (pop != ReaderPop.import ||
              !Restrictions.shared.locksTool(LockedTool.import)) {
            onPop(pop);
          }
        },
        child: _side(_places(context, width)),
      );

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

  /// The library: Scores, Setlists, Search and Import, all alike.
  List<Widget> _places(BuildContext context, double width) {
    final l10n = context.l10n;
    Widget button(IconData icon, String name, ReaderPop pop) =>
        DragOpenTarget<ReaderPop>(
          value: pop,
          child: _button(icon, name, width, pop),
        );
    return [
      for (final b in [
        button(TopBarIcons.scores, l10n.toolbarScores, ReaderPop.scores),
        button(TopBarIcons.setlists, l10n.toolbarSetlists, ReaderPop.setlists),
        button(TopBarIcons.search, l10n.commonSearch, ReaderPop.search),
      ])
        _needsScore(b),
      // A score window doesn't import: that's the main app's.
      if (!WindowMode.scoreWindow)
        KeyedSubtree(
          key: importKey,
          child: button(
            TopBarIcons.import,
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
          icon: TopBarIcons.annotate,
          tooltip: l10n.toolsAnnotate,
          width: width,
          onTap: onAnnotate,
        ),
      _button(
        TopBarIcons.bookmarks,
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
      _button(TopBarIcons.more, l10n.commonMore, width, ReaderPop.tools),
    ];
    return [for (final b in buttons) _needsScore(b)];
  }
}
