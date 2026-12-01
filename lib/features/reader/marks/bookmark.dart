import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';

/// A bookmark: a page, or a range of pages ([end]). Pages are 0-based.
///
/// With [ownItem] on, the range is also an item in the library: a score of
/// its own (uid [item]) that shows these pages of this score's PDF, with
/// its own details, and that can go into setlists (see `bookmark_items`).
class Bookmark {
  Bookmark({
    required this.title,
    required this.start,
    required this.color,
    this.end,
    this.ownItem = false,
    this.item = '',
  });

  String title;
  int start;
  int? end;
  Color color;
  bool ownItem;

  /// Uid of the item made from this bookmark ('' until there is one).
  String item;

  /// The last page it covers.
  int get last => end ?? start;

  /// "p. 3" or "pp. 3–5", for the bookmarks list.
  String pages(AppLocalizations l10n) => end == null || end == start
      ? l10n.bookmarkPage(start + 1)
      : l10n.bookmarkPageRange(start + 1, end! + 1);
}
