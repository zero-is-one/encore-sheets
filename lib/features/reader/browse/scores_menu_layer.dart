import 'package:material_ui/material_ui.dart';

import '../../../core/sample_data/sample_library.dart';
import '../../library/widgets/library_options.dart';
import 'add_to_setlist_menu.dart';
import 'row_menu.dart';
import 'row_menu_layer.dart';
import 'row_menu_parts.dart';
import 'score_row_menu.dart';

/// Which menu is open in the Scores popover.
enum ScoresMenuKind {
  /// A row's ⋯ menu (one score).
  actions,

  /// Add to setlist, for the scores.
  addTo,

  /// The libraries to put the score in.
  libraries,
}

/// A menu open in the Scores popover, anchored to the button that opened
/// it (screen rect), for [scoreIds].
typedef ScoresMenu = ({Rect anchor, List<int> scoreIds, ScoresMenuKind kind});

/// The Scores popover's open [menu] (see [rowMenuLayer]). A row's menu
/// ([ScoreRowMenu]) is the wide one, with the score's pages, where that
/// fits in the popover's frame [box] and [height]; else the narrow one,
/// inside the panel ([width]). Each action is given the score's id; one
/// left out has no item. [onNewSetlist] gets a setlist made from the
/// Add to setlist picker ([AddToSetlistMenu], in the panel's place), whose
/// back arrow calls [onBack].
List<Widget> scoresMenuLayer({
  required ScoresMenu menu,
  required RenderBox box,
  required double width,
  required double height,
  required VoidCallback onClose,
  required VoidCallback onBack,
  required ValueChanged<int> onOpen,
  ValueChanged<int>? onNewTab,
  ValueChanged<int>? onNewWindow,
  ValueChanged<int>? onEditMetadata,
  ValueChanged<int>? onAddTo,
  ValueChanged<int>? onShare,
  ValueChanged<int>? onDuplicate,
  ValueChanged<int>? onLibraries,
  ValueChanged<int>? onSelect,
  ValueChanged<int>? onRemove,
  ValueChanged<int>? onDelete,
  ValueChanged<Setlist>? onNewSetlist,
}) {
  final scoreIds = menu.scoreIds;
  final scoreId = scoreIds.first;
  // Gone for good since the menu opened (deleted on another device).
  if (Library.shared.tryById(scoreId) == null) return const [];
  if (menu.kind == ScoresMenuKind.addTo) {
    final size = Size(width, height);
    return addToSetlistLayer(
      size: size,
      onClose: onClose,
      child: AddToSetlistMenu(
        scoreIds: scoreIds,
        size: size,
        onDone: onClose,
        onBack: onBack,
        onCreated: onNewSetlist,
      ),
    );
  }
  VoidCallback? bind(ValueChanged<int>? f) =>
      f == null ? null : () => f(scoreId);
  const wideSize = Size(RowMenu.wideWidth, RowMenu.wideHeight);
  final wide =
      menu.kind == ScoresMenuKind.actions &&
      wideMenuFits(box, height, wideSize);
  final (size, child) = switch (menu.kind) {
    ScoresMenuKind.actions => (
      wide ? wideSize : const Size(RowMenu.width, RowMenu.height),
      ScoreRowMenu(
        score: scoreById(scoreId),
        wide: wide,
        onOpen: () => onOpen(scoreId),
        onNewTab: bind(onNewTab),
        onNewWindow: bind(onNewWindow),
        onEditMetadata: bind(onEditMetadata),
        // The setlist and library pickers take the menu's place.
        onAddTo: bind(onAddTo),
        onShare: bind(onShare),
        onDuplicate: bind(onDuplicate),
        onLibraries: bind(onLibraries),
        onSelect: bind(onSelect),
        onRemove: bind(onRemove),
        onDelete: bind(onDelete),
      ),
    ),
    ScoresMenuKind.addTo => throw StateError('shown above'),
    ScoresMenuKind.libraries => (
      const Size(RowMenuLibraries.width, RowMenuLibraries.height),
      RowMenuLibraries(
        options: ListenableBuilder(
          listenable: Library.shared,
          builder: (_, _) => ScoreLibraryOptions(scoreIds: scoreIds),
        ),
      ),
    ),
  };
  return rowMenuLayer(
    anchor: menu.anchor,
    box: box,
    width: width,
    height: height,
    size: size,
    wide: wide,
    onClose: onClose,
    child: child,
  );
}
