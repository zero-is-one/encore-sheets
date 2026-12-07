import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../core/sample_data/sample_library.dart';
import '../widgets/score_menus.dart';
import 'score_row_menu.dart';

/// A menu open in the Scores popover, anchored to the button that opened
/// it (screen rect): a row's ⋯ menu ([actions], one score), or "add to
/// setlist" for [scoreIds].
typedef ScoresMenu = ({Rect anchor, List<int> scoreIds, bool actions});

/// The Scores popover's open [menu] over a tap-to-close scrim, for the
/// panel's overlays: right-aligned under (or, near the bottom, above) its
/// button, inside the panel ([width] × [height]). [box] is the popover's
/// render box, the overlays' frame.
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
  ValueChanged<int>? onPreview,
  ValueChanged<int>? onNewTab,
  ValueChanged<int>? onSelect,
}) {
  final topLeft = box.globalToLocal(menu.anchor.topLeft);
  final bottomRight = box.globalToLocal(menu.anchor.bottomRight);
  final scoreIds = menu.scoreIds;
  final menuWidth = menu.actions ? ScoreRowMenu.width : 280.0;
  final menuHeight = menu.actions ? ScoreRowMenu.height : 330.0;
  final below = bottomRight.dy + 8 + menuHeight <= height;
  final scoreId = scoreIds.first;
  return [
    Positioned.fill(
      child: GestureDetector(behavior: HitTestBehavior.opaque, onTap: onClose),
    ),
    Positioned(
      left: (bottomRight.dx - menuWidth).clamp(
        8,
        math.max(8, width - menuWidth - 8),
      ),
      top: below ? bottomRight.dy + 8 : null,
      bottom: below ? null : height - topLeft.dy + 8,
      child: menu.actions
          ? ScoreRowMenu(
              score: scoreById(scoreId),
              favorite: favorites.contains(scoreId),
              onFavorite: () => onFavorite(scoreId),
              // The setlist picker takes the menu's place.
              onAddTo: () => onAddTo(scoreId),
              onEditMetadata: () => onEditMetadata(scoreId),
              onPreview: switch (onPreview) {
                final preview? => () => preview(scoreId),
                null => null,
              },
              onNewTab: switch (onNewTab) {
                final open? => () => open(scoreId),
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
