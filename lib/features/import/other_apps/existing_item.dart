import '../../../core/library/library.dart';
import '../../../core/models/score.dart';

/// Whether [book], a library score made from a backup's PDF of [pages]
/// pages, has had its pages changed since: the backup's page numbers may no
/// longer name the same pages in it. [samePdf]: it still holds that PDF
/// (`ImportFingerprints.stillHolds`); moving pages leaves their number.
bool bookChanged(
  Library library,
  Score book,
  int pages, {
  required bool samePdf,
}) => !samePdf || library.byId(book.id).pages != pages;

/// The item of [book] (made from a PDF of [pages] pages) that a backup's
/// song on pages [from]–[to] already is. In a book whose pages changed
/// since, that's the one with its [title] and length, wherever it is now.
/// Several songs can be the same pages (a chart kept twice, marked
/// differently): each gets the item with its title, never one of those
/// [taken] already or one named after another of the backup's [titles]
/// (lower case).
Score? existingItem(
  Library library,
  Score book, {
  required int from,
  required int to,
  required int pages,
  required bool samePdf,
  required String title,
  Set<int> taken = const {},
  Set<String> titles = const {},
}) {
  final changed = bookChanged(library, book, pages, samePdf: samePdf);
  final name = title.trim().toLowerCase();
  String named(Score i) => i.title.trim().toLowerCase();
  final there = [
    for (final i in library.itemsOf(book))
      if (!library.isTrashed(i.id) &&
          !taken.contains(i.id) &&
          (changed
              ? named(i) == name && i.pages == to - from + 1
              : i.from == from && i.to == to))
        i,
  ];
  // Renamed here since, it's still that song.
  return there.where((i) => named(i) == name).firstOrNull ??
      there.where((i) => !titles.contains(named(i))).firstOrNull;
}
