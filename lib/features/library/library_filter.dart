import '../../core/sample_data/sample_library.dart';
import 'library_view.dart';

/// The scores to show for a library view: the [setlist]'s scores (or the
/// whole library), narrowed by [kind], the filter [chip] and the search
/// [query], in [sort] order.
List<Score> filterScores({
  required Setlist? setlist,
  required LibraryViewKind kind,
  required Set<int> favorites,
  required String chip,
  required String query,
  required ScoreSort sort,
}) {
  var list = setlist?.scores ?? [...sampleScores];
  switch (kind) {
    case LibraryViewKind.favorites:
      list = list.where((s) => favorites.contains(s.id)).toList();
    case LibraryViewKind.annotated:
      list = list.where((s) => s.annotated).toList();
    case LibraryViewKind.recent:
      list = list.take(8).toList();
    case LibraryViewKind.all:
    case LibraryViewKind.setlist:
      break;
  }
  if (chip != 'All') {
    list = list.where((s) => s.era == chip || s.tags.contains(chip)).toList();
  }
  final q = query.toLowerCase();
  if (q.isNotEmpty) {
    list = list
        .where(
          (s) => [
            s.title,
            s.subtitle,
            s.composer,
            s.era,
            ...s.tags,
          ].join(' ').toLowerCase().contains(q),
        )
        .toList();
  }
  switch (sort) {
    case ScoreSort.title:
      list.sort((a, b) => a.title.compareTo(b.title));
    case ScoreSort.composer:
      list.sort((a, b) => a.composerSurname.compareTo(b.composerSurname));
    case ScoreSort.pages:
      list.sort((a, b) => b.pages.compareTo(a.pages));
    case ScoreSort.recent:
      break;
  }
  return list;
}

/// Section titles for the library views that are not a setlist.
const libraryViewTitles = {
  LibraryViewKind.all: 'All scores',
  LibraryViewKind.recent: 'Recently opened',
  LibraryViewKind.favorites: 'Favorites',
  LibraryViewKind.annotated: 'Annotated',
};

/// Subtitle under the library heading: search, setlist or library summary.
String librarySubtitle({required String query, required Setlist? setlist}) =>
    query.isNotEmpty
    ? 'Results for “$query”'
    : setlist != null
    ? '${setlist.scoreIds.length} scores · ${setlist.minutes} min · ${setlist.meta}'
          '${setlist.active ? ' · playing ${setlist.position} of ${setlist.scoreIds.length}' : ''}'
    : '${sampleScores.length} scores · ${sampleSetlists.length} setlists · 11 composers';
