/// Which slice of the library is shown (sidebar selection).
class LibraryView {
  const LibraryView._(this.kind, [this.setlistId]);

  const LibraryView.setlist(String id) : this._(LibraryViewKind.setlist, id);

  static const all = LibraryView._(LibraryViewKind.all);
  static const recent = LibraryView._(LibraryViewKind.recent);
  static const favorites = LibraryView._(LibraryViewKind.favorites);
  static const annotated = LibraryView._(LibraryViewKind.annotated);

  final LibraryViewKind kind;
  final String? setlistId;

  @override
  bool operator ==(Object other) =>
      other is LibraryView &&
      other.kind == kind &&
      other.setlistId == setlistId;

  @override
  int get hashCode => Object.hash(kind, setlistId);
}

enum LibraryViewKind { all, recent, favorites, annotated, setlist }

enum ScoreSort {
  recent('Recently opened'),
  title('Title A–Z'),
  composer('Composer'),
  pages('Page count');

  const ScoreSort(this.label);
  final String label;
}

/// How scores are laid out: cover cards, rows with a cover thumbnail, or
/// single-line rows without one.
enum ScoreLayout { grid, list, compact }
