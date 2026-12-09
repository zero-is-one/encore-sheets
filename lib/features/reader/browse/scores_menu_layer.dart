import 'package:material_ui/material_ui.dart';

import '../../../core/sample_data/sample_library.dart';
import '../../library/widgets/library_options.dart';
import '../widgets/score_menus.dart';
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

/// The Scores popover's open [menu] (see [rowMenuLayer]). A row's menu is
/// the wide one, with the score's pages ([onOpen] given), where that fits
/// in the popover's frame [box] and [height]; else the narrow one, inside
/// the panel ([width]).
List<Widget> scoresMenuLayer({
  required ScoresMenu menu,
  required RenderBox box,
  required double width,
  required double height,
  required VoidCallback onClose,
  required ValueChanged<int> onAddTo,
  required ValueChanged<int> onLibraries,
  required ValueChanged<int> onEditMetadata,
  void Function(int id, int page)? onOpen,
  ValueChanged<int>? onPreview,
  ValueChanged<int>? onNewTab,
  void Function(int id, int? page)? onNewWindow,
  ValueChanged<int>? onSelect,
  ValueChanged<int>? onRemove,
}) {
  final scoreIds = menu.scoreIds;
  final scoreId = scoreIds.first;
  const wideSize = Size(ScoreRowMenu.wideWidth, ScoreRowMenu.wideHeight);
  final wide =
      menu.kind == ScoresMenuKind.actions &&
      onOpen != null &&
      wideMenuFits(box, height, wideSize);
  final (size, child) = switch (menu.kind) {
    ScoresMenuKind.actions => (
      wide ? wideSize : const Size(ScoreRowMenu.width, ScoreRowMenu.height),
      ScoreRowMenu(
        score: scoreById(scoreId),
        // The setlist and library pickers take the menu's place.
        onAddTo: () => onAddTo(scoreId),
        onLibraries: () => onLibraries(scoreId),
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
        onRemove: switch (onRemove) {
          final remove? => () => remove(scoreId),
          null => null,
        },
      ),
    ),
    ScoresMenuKind.addTo => (
      const Size(280, 330),
      AddToSetlistMenu(scoreIds: scoreIds, onDone: onClose),
    ),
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
