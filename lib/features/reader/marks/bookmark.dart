import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import 'three_way.dart';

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

/// The ways to tell a bookmark in another copy of the list, the surest
/// first (see [pairUp]).
final _same = <bool Function(Bookmark a, Bookmark b)>[
  (a, b) =>
      a.title == b.title &&
      a.start == b.start &&
      a.end == b.end &&
      a.color == b.color &&
      a.ownItem == b.ownItem &&
      (a.item == b.item || a.item.isEmpty || b.item.isEmpty),
  (a, b) => a.item.isNotEmpty && a.item == b.item,
  (a, b) => a.title == b.title && a.start == b.start,
  (a, b) => a.start == b.start && a.end == b.end,
  (a, b) => a.title == b.title,
];

/// Brings [into] in line with [from]: the bookmarks both have are updated
/// in place (so one held open in an editor stays the one on screen), the
/// rest added or dropped.
void mergeBookmarks(List<Bookmark> into, List<Bookmark> from) {
  final pairs = pairUp(from, into, _same, lastOne: true);
  final merged = [
    for (final (i, b) in from.indexed)
      if (pairs[i] case final at?)
        into[at]
          ..title = b.title
          ..start = b.start
          ..end = b.end
          ..color = b.color
          ..ownItem = b.ownItem
          ..item = b.item
      else
        b,
  ];
  into
    ..clear()
    ..addAll(merged);
}

/// Puts in [into] what a score window changed, from [was] to [now], and
/// leaves what else is there. Returns, for each of [now], the bookmark it
/// is in [into] (null: deleted here meanwhile).
List<Bookmark?> takeBookmarkChanges(
  List<Bookmark> into, {
  required List<Bookmark> was,
  required List<Bookmark> now,
}) => mergeChanges(
  into: into,
  was: was,
  now: now,
  same: _same,
  take: (b, was, now) {
    if (now.title != was.title) b.title = now.title;
    if (now.start != was.start) b.start = now.start;
    if (now.end != was.end) b.end = now.end;
    if (now.color != was.color) b.color = now.color;
    if (now.ownItem != was.ownItem) b.ownItem = now.ownItem;
  },
);
