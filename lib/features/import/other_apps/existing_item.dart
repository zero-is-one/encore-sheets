import '../../../core/library/library.dart';
import '../../../core/models/score.dart';

/// Whether [book], a library score made from a backup's PDF of [pages]
/// pages, has had pages added or removed since: the backup's page numbers
/// no longer name the same pages in it.
bool bookChanged(Library library, Score book, int pages) =>
    library.byId(book.id).pages != pages;

/// The item of [book] (made from a PDF of [pages] pages) that a backup's
/// song on pages [from]–[to] already is. In a book whose pages changed
/// since, that's the one with its [title] and length, wherever it is now.
Score? existingItem(
  Library library,
  Score book, {
  required int from,
  required int to,
  required int pages,
  required String title,
}) {
  final changed = bookChanged(library, book, pages);
  final name = title.trim().toLowerCase();
  return library.itemsOf(book).where((i) {
    if (library.isTrashed(i.id)) return false;
    if (!changed) return i.from == from && i.to == to;
    return i.title.trim().toLowerCase() == name && i.pages == to - from + 1;
  }).firstOrNull;
}
