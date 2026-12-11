import '../../../core/l10n/l10n.dart';

/// A kind of row in the search popover: the best match, or one kind of
/// thing found.
enum SearchKind {
  best,
  scores,

  /// Pages whose printed text matches.
  pages,
  setlists,
  tools,
  settings;

  String label(AppLocalizations l10n) => switch (this) {
    best => l10n.searchBestMatch,
    scores => l10n.toolbarScores,
    pages => l10n.searchInScores,
    setlists => l10n.setlistsTitle,
    tools => l10n.toolsTitle,
    settings => l10n.settingsTitle,
  };
}
