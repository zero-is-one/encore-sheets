import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../core/sample_data/sample_library.dart';
import '../widgets/score_menus.dart';
import 'score_row_menu.dart';

/// A menu open in the Scores popover, anchored to the button that opened
/// it (screen rect): a row's ⋯ menu ([actions], one score), or "add to
/// setlist" for [scoreIds].
typedef ScoresMenu = ({Rect anchor, List<int> scoreIds, bool actions});

/// How far right of its button the wide menu's right edge goes (still
/// kept on screen).
const _wideShift = 120.0;

/// The Scores popover's open [menu] over a tap-to-close scrim, for the
/// panel's overlays: right-aligned under (or, near the bottom, above) its
/// button. [box] is the popover's render box, the overlays' frame; it
/// reaches the screen's right edge. A row's menu is the wide one, with the
/// score's pages ([onOpen] given), where that fits in [box] and [height];
/// else the narrow one, inside the panel ([width]).
List<Widget> scoresMenuLayer({
  required ScoresMenu menu,
  required RenderBox box,
  required double width,
  required double height,
  required Set<int> favorites,
  required VoidCallback onClose,
  required ValueChanged<int> onFavorite,
  required ValueChanged<int> onAddTo,
  required ValueChanged<int> onEditMetadata,
  void Function(int id, int page)? onOpen,
  ValueChanged<int>? onPreview,
  ValueChanged<int>? onNewTab,
  void Function(int id, int? page)? onNewWindow,
  ValueChanged<int>? onSelect,
}) {
  final topLeft = box.globalToLocal(menu.anchor.topLeft);
  final bottomRight = box.globalToLocal(menu.anchor.bottomRight);
  final scoreIds = menu.scoreIds;
  final room = box.size.width;
  final wide =
      menu.actions &&
      onOpen != null &&
      room >= ScoreRowMenu.wideWidth + 16 &&
      height >= ScoreRowMenu.wideHeight + 16;
  final menuWidth = wide
      ? ScoreRowMenu.wideWidth
      : menu.actions
      ? ScoreRowMenu.width
      : 280.0;
  final menuHeight = wide
      ? ScoreRowMenu.wideHeight
      : menu.actions
      ? ScoreRowMenu.height
      : 330.0;
  final below = bottomRight.dy + 8 + menuHeight <= height;
  // The wide menu may reach past the panel, toward the screen's edge.
  final across = wide ? room : width;
  // The wide one sits further right than its button, out over the space
  // beside the panel, so less of the list is covered.
  final right = bottomRight.dx + (wide ? _wideShift : 0);
  final scoreId = scoreIds.first;
  return [
    Positioned.fill(
      child: GestureDetector(behavior: HitTestBehavior.opaque, onTap: onClose),
    ),
    Positioned(
      left: (right - menuWidth).clamp(8, math.max(8, across - menuWidth - 8)),
      top: below
          ? bottomRight.dy + 8
          // The wide one is never pushed off the top.
          : wide
          ? math.max(8, topLeft.dy - 8 - menuHeight)
          : null,
      bottom: below || wide ? null : height - topLeft.dy + 8,
      child: menu.actions
          ? ScoreRowMenu(
              score: scoreById(scoreId),
              favorite: favorites.contains(scoreId),
              onFavorite: () => onFavorite(scoreId),
              // The setlist picker takes the menu's place.
              onAddTo: () => onAddTo(scoreId),
              onEditMetadata: () => onEditMetadata(scoreId),
              wide: wide,
              onOpen: switch (onOpen) {
                final open? => (page) => open(scoreId, page),
                null => null,
              },
              onPreview: switch (onPreview) {
                final preview? => () => preview(scoreId),
                null => null,
              },
              onNewTab: switch (onNewTab) {
                final open? => () => open(scoreId),
                null => null,
              },
              onNewWindow: switch (onNewWindow) {
                final open? => (page) => open(scoreId, page),
                null => null,
              },
              onSelect: switch (onSelect) {
                final select? => () => select(scoreId),
                null => null,
              },
            )
          : AddToSetlistMenu(scoreIds: scoreIds, onDone: onClose),
    ),
  ];
}
