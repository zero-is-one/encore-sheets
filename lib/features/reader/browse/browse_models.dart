import '../../../core/l10n/l10n.dart';

/// Sort order of the Scores popover.
enum ScoreSort {
  recent,
  title,
  composer,
  pages;

  String label(AppLocalizations l10n) => switch (this) {
    recent => l10n.browseSortRecent,
    title => l10n.browseSortTitle,
    composer => l10n.browseSortComposer,
    pages => l10n.browseSortPages,
  };
}

/// How the Scores and Setlists popovers list their items: rows with a
/// cover thumbnail, or single-line rows without one.
enum ListLayout { list, compact }
