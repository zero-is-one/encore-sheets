/// Sort order of the Scores popover.
enum ScoreSort {
  recent('Recently opened'),
  title('Title A–Z'),
  composer('Composer'),
  pages('Page count');

  const ScoreSort(this.label);
  final String label;
}

/// How the Scores and Setlists popovers list their items: rows with a
/// cover thumbnail, or single-line rows without one.
enum ListLayout { list, compact }
