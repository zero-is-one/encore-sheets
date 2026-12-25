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
import 'toolbar_button.dart';

/// Reader toolbar: Scores, Setlists, Search and Import at the left, the
/// centered title (with the setlist eyebrow and ‹ › in a setlist), and
/// Annotate, Bookmarks, Practice (see [PracticeButton]) and the tools menu
/// at the right.
///
/// All eight buttons look alike ([_Look]): soft pills with their names where
/// both sides have room, else names under the icons, else (phones, narrow
/// windows) 40×40 icons with tooltips. The bar is as tall with each. The button whose popover is open turns amber. Sliding
/// a finger across the library buttons opens each one's popover in turn.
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

  /// Shares of the bar's width: equal sides keep the title centered.
  static const _sideFlex = 5;
  static const _titleFlex = 4;
  static const _padding = 12.0;

  /// Phones, whose screens are less than this across, keep plain icons.
  static const _tablet = 600.0;

  /// Gap between buttons: wider between pills, tighter between icons so
  /// four 40px icons fit a side of the narrowest bar.
  static const _pillGap = 6.0;
  static const _iconGap = 4.0;
  static const _stackGap = 2.0;

  /// Below this share of width a side can't hold four 40px icons (plus
  /// slack): Search and Import fold into the More menu, and each side
  /// takes only what its buttons need, the title the rest.
  static const _fourIcons = 4 * 40 + 3 * _iconGap + 8;

  /// Whether a bar [width] px wide (inside its padding) folds Search and
  /// Import into the More menu.
  static bool _foldsAt(double width) =>
      width * _sideFlex / (2 * _sideFlex + _titleFlex) < _fourIcons;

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
                        final side =
                            box.maxWidth *
                            _sideFlex /
                            (2 * _sideFlex + _titleFlex);
                        final look = _lookFor(context, side);
                        // The empty library keeps Import: it points there.
                        final fold = score != null && _foldsAt(box.maxWidth);
                        // Folded, a side is as wide as its buttons.
                        Widget share(Widget side) => fold
                            ? side
                            : Expanded(flex: _sideFlex, child: side);
                        return Row(
                          children: [
                            share(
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
                                child: _side(
                                  _places(context, look, fold: fold),
                                  look,
                                  fit: fold,
                                ),
                              ),
                            ),
                            // Fills its share (so the sides stay at the edges)
                            // and centers the title within it.
                            Expanded(
                              flex: _titleFlex,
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
                            share(
                              _side(
                                _tools(context, look),
                                look,
                                end: true,
                                fit: fold,
                              ),
                            ),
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

  /// The fullest look with which both sides fit their four buttons in
  /// [side] px.
  _Look _lookFor(BuildContext context, double side) {
    final l10n = context.l10n;
    final key = (
      l10n,
      Directionality.of(context),
      MediaQuery.textScalerOf(context),
    );
    final cached = _labelWidths[context];
    final _LookWidths widths;
    if (cached != null && cached.key == key) {
      widths = cached;
    } else {
      final sides = [
        [
          l10n.toolbarScores,
          l10n.toolbarSetlists,
          l10n.commonSearch,
          l10n.browseImport,
        ],
        [
          l10n.toolsAnnotate,
          l10n.toolbarBookmarks,
          l10n.toolsGroupPractice,
          l10n.commonMore,
        ],
      ];
      double widest(
        double Function(BuildContext, String) width,
        double gap,
        double slack,
      ) => [
        for (final names in sides)
          names.fold(0.0, (sum, n) => sum + width(context, n)) +
              gap * (names.length - 1) +
              slack,
      ].reduce(math.max);
      widths = _labelWidths[context] = (
        key: key,
        // Slack for glyph advances wider than nominal.
        pills: widest(toolbarPillWidth, _pillGap, 8),
        // These are set to the width measured.
        stacked: widest(toolbarStackWidth, _stackGap, 0),
      );
    }
    if (side >= widths.pills) return _Look.pills;
    return side >= widths.stacked &&
            MediaQuery.sizeOf(context).shortestSide >= _tablet
        ? _Look.stacked
        : _Look.icons;
  }

  // The layout element survives piece changes. Measure its eight labels
  // again only when the text or its metrics change.
  static final _labelWidths = Expando<_LookWidths>();

  /// [button] as it shows without a score: dimmed and inert.
  Widget _needsScore(Widget button) => score == null
      ? IgnorePointer(child: Opacity(opacity: 0.3, child: button))
      : button;

  /// One side's buttons; [fit]: only as wide as they are.
  Widget _side(
    List<Widget> buttons,
    _Look look, {
    bool end = false,
    bool fit = false,
  }) => Row(
    mainAxisSize: fit ? MainAxisSize.min : MainAxisSize.max,
    mainAxisAlignment: end ? MainAxisAlignment.end : MainAxisAlignment.start,
    spacing: switch (look) {
      _Look.pills => _pillGap,
      _Look.stacked => _stackGap,
      _Look.icons => _iconGap,
    },
    children: buttons,
  );

  /// The library: Scores, Setlists, Search and Import, all alike. When the
  /// bar is too narrow ([fold]), Search and Import live in the More menu.
  List<Widget> _places(BuildContext context, _Look look, {required bool fold}) {
    final l10n = context.l10n;
    Widget button(IconData icon, String name, ReaderPop pop) =>
        DragOpenTarget<ReaderPop>(
          value: pop,
          child: ToolbarButton(
            icon: icon,
            tooltip: name,
            label: look.named ? name : null,
            stacked: look == _Look.stacked,
            filled: true,
            instant: true,
            active: openPop == pop,
            onTap: () => onPop(pop),
          ),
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
  List<Widget> _tools(BuildContext context, _Look look) {
    final l10n = context.l10n;
    final stacked = look == _Look.stacked;
    final buttons = [
      // A score window shows the markings but doesn't edit them.
      if (!WindowMode.scoreWindow)
        ToolbarButton(
          icon: TablerIcons.brush,
          tooltip: l10n.toolsAnnotate,
          label: look.named ? l10n.toolsAnnotate : null,
          stacked: stacked,
          filled: true,
          instant: true,
          onTap: onAnnotate,
        ),
      ToolbarButton(
        icon: TablerIcons.bookmark,
        tooltip: l10n.toolbarBookmarks,
        label: look.named ? l10n.toolbarBookmarks : null,
        stacked: stacked,
        filled: true,
        instant: true,
        active: openPop == ReaderPop.bookmarks,
        onTap: () => onPop(ReaderPop.bookmarks),
      ),
      PracticeButton(
        metronome: metronome,
        tools: tools,
        label: look.named ? l10n.toolsGroupPractice : null,
        stacked: stacked,
        filled: true,
        active: openPop == ReaderPop.practice,
        onTap: () => onPop(ReaderPop.practice),
      ),
      ToolbarButton(
        icon: TablerIcons.tools,
        tooltip: l10n.commonMore,
        label: look.named ? l10n.commonMore : null,
        stacked: stacked,
        filled: true,
        instant: true,
        active: openPop == ReaderPop.tools,
        onTap: () => onPop(ReaderPop.tools),
      ),
    ];
    return [for (final b in buttons) _needsScore(b)];
  }
}

/// How the bar's buttons are drawn, fullest first.
enum _Look {
  /// Name beside the icon.
  pills,

  /// Name under the icon.
  stacked,

  /// No name.
  icons;

  bool get named => this != icons;
}

/// The width a side needs for each named [_Look], as measured for [key].
typedef _LookWidths = ({Object key, double pills, double stacked});
