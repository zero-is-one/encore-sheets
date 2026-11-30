import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../core/sample_data/sample_library.dart';
import '../../import/templates.dart';
import '../../import/widgets/import_menu.dart';
import '../widgets/score_menus.dart';
import 'score_row_menu.dart';

/// A menu open in the Scores popover, anchored to the button that opened
/// it (screen rect): the import menu (no [scoreIds]), a row's ⋯ menu
/// ([actions], one score), or "add to setlist" for [scoreIds].
typedef ScoresMenu = ({Rect anchor, List<int>? scoreIds, bool actions});

/// The Scores popover's open [menu] over a tap-to-close scrim, for the
/// panel's overlays: the import menu beside the Import button, to the
/// panel's right; the others right-aligned under (or, near the bottom,
/// above) their button, inside the panel ([width] × [height]). [box] is the
/// popover's render box, the overlays' frame.
List<Widget> scoresMenuLayer({
  required ScoresMenu menu,
  required RenderBox box,
  required double width,
  required double height,
  required Set<int> favorites,
  required VoidCallback onClose,
  required ValueChanged<int> onFavorite,
  required ValueChanged<int> onAddTo,
  required ValueChanged<ImportSource> onImport,
  required ValueChanged<ScoreTemplate> onTemplate,
}) {
  final topLeft = box.globalToLocal(menu.anchor.topLeft);
  final bottomRight = box.globalToLocal(menu.anchor.bottomRight);
  final scoreIds = menu.scoreIds;
  final Positioned placed;
  if (scoreIds == null) {
    const menuWidth = 260.0;
    placed = Positioned(
      // Beside the button, or as far right as the screen allows.
      left: math.min(
        bottomRight.dx + 12,
        math.max(8, box.size.width - menuWidth - 8),
      ),
      top: topLeft.dy,
      child: ImportMenu(
        onSource: (s) {
          onClose();
          onImport(s);
        },
        onTemplate: (t) {
          onClose();
          onTemplate(t);
        },
      ),
    );
  } else {
    final menuWidth = menu.actions ? ScoreRowMenu.width : 280.0;
    final menuHeight = menu.actions ? ScoreRowMenu.height : 330.0;
    final below = bottomRight.dy + 8 + menuHeight <= height;
    final scoreId = scoreIds.first;
    placed = Positioned(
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
            )
          : AddToSetlistMenu(scoreIds: scoreIds, onDone: onClose),
    );
  }
  return [
    Positioned.fill(
      child: GestureDetector(behavior: HitTestBehavior.opaque, onTap: onClose),
    ),
    placed,
  ];
}
