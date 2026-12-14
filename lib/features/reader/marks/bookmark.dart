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

/// Brings [into] in line with [from], by position: the bookmarks both have
/// are updated in place (so one held open in an editor stays the one on
/// screen), the rest added or dropped at the end.
void mergeBookmarks(List<Bookmark> into, List<Bookmark> from) {
  for (var i = 0; i < from.length && i < into.length; i++) {
    final b = from[i];
    into[i]
      ..title = b.title
      ..start = b.start
      ..end = b.end
      ..color = b.color
      ..ownItem = b.ownItem
      ..item = b.item;
  }
  if (into.length > from.length) into.removeRange(from.length, into.length);
  if (from.length > into.length) into.addAll(from.skip(into.length));
}
