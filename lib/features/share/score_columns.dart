import '../../core/csv_file.dart';
import '../../core/l10n/l10n.dart';
import '../../core/library/library.dart';
import '../../core/models/score.dart';
import '../library/library_actions.dart';
import 'share_export.dart';

/// A column of a score list as a spreadsheet: its [name], and what it says
/// about a score (text, or a whole number).
class ScoreColumn {
  const ScoreColumn(this.id, this.name, this.of);

  /// Stays the same whatever the app's language.
  final String id;
  final String name;
  final Object Function(Score s) of;
}

/// What's in a cell with several values.
String _joined(Iterable<String> values) => values.join('; ');

/// "0:02:50": what a spreadsheet reads as a length, not a time of day.
String _length(int seconds) {
  String two(int n) => '$n'.padLeft(2, '0');
  return '${seconds ~/ 3600}:${two(seconds ~/ 60 % 60)}:${two(seconds % 60)}';
}

/// Every column a score list can have, in the file's order: the details
/// kept about a score, the user's own categories among them.
List<ScoreColumn> scoreColumns(AppLocalizations l10n) {
  final library = Library.shared;
  final setlists = <int, List<String>>{};
  for (final l in library.setlists) {
    for (final id in l.scoreIds.toSet()) {
      (setlists[id] ??= []).add(l.name);
    }
  }
  String day(DateTime? d) => d == null ? '' : isoDay(d.toLocal());
  Object number(int n) => n == 0 ? '' : n;
  return [
    ScoreColumn('title', l10n.detailsFieldTitle, (s) => s.title),
    ScoreColumn(
      'composers',
      l10n.detailsFieldComposers,
      (s) => _joined(s.composers),
    ),
    ScoreColumn('genres', l10n.detailsFieldGenres, (s) => _joined(s.genres)),
    ScoreColumn('key', l10n.detailsFieldKey, (s) => s.keySignature),
    ScoreColumn(
      'duration',
      l10n.detailsFieldDuration,
      (s) => switch (s.seconds) {
        final seconds? => _length(seconds),
        null => '',
      },
    ),
    for (final c in library.visibleCategories)
      ScoreColumn(
        '$_category${c.uid}',
        c.name,
        (s) => _joined(library.categoryValuesOf(s, c.uid)),
      ),
    ScoreColumn('tags', l10n.detailsFieldTags, (s) => _joined(s.tags)),
    ScoreColumn(
      'difficulty',
      l10n.detailsFieldDifficulty,
      (s) => number(s.difficulty),
    ),
    ScoreColumn('rating', l10n.detailsFieldRating, (s) => number(s.rating)),
    ScoreColumn('pages', l10n.shareLinePages, (s) => s.pages),
    ScoreColumn(
      'setlists',
      l10n.detailsSectionSetlists,
      (s) => _joined(setlists[s.id] ?? const []),
    ),
    if (!library.hasOneLibrary)
      ScoreColumn(
        'libraries',
        l10n.detailsSectionLibraries,
        (s) => _joined([
          for (final l in library.libraries)
            if (s.libraries.contains(l.uid)) libraryName(l10n, l),
        ]),
      ),
    ScoreColumn('played', l10n.shareColumnLastPlayed, (s) => day(s.openedAt)),
    ScoreColumn('added', l10n.shareColumnAdded, (s) => day(s.addedAt)),
    ScoreColumn('edited', l10n.shareColumnEdited, (s) => day(s.updatedAt)),
    ScoreColumn(
      'marked',
      l10n.shareLineMarkings,
      (s) => s.annotated ? l10n.shareColumnYes : '',
    ),
    ScoreColumn(
      'book',
      l10n.shareColumnBook,
      (s) => switch (library.parentOf(s)) {
        final book? => pagesName(l10n, book.title, (from: s.from, to: s.to)),
        null => '',
      },
    ),
  ];
}

const _category = 'category:';

/// The ids of the [columns] on at first: what tells the scores apart, more
/// of it for a whole library ([library]) than for a few scores.
Set<String> usualColumns(List<ScoreColumn> columns, {required bool library}) {
  final usual = {
    'title',
    'composers',
    'key',
    'duration',
    if (library) ...['genres', 'tags'],
  };
  return {
    for (final c in columns)
      if (usual.contains(c.id) || c.id.startsWith(_category)) c.id,
  };
}

/// [scores] as a spreadsheet called [name] with those [columns], numbered
/// in their order when [numbered] (a setlist).
CsvFile scoresCsv(
  AppLocalizations l10n,
  List<Score> scores, {
  required String name,
  required List<ScoreColumn> columns,
  bool numbered = false,
}) => CsvFile(
  name: name,
  columns: [
    if (numbered) l10n.shareColumnNumber,
    for (final c in columns) c.name,
  ],
  rows: [
    for (final (i, s) in scores.indexed)
      [if (numbered) i + 1, for (final c in columns) c.of(s)],
  ],
);
