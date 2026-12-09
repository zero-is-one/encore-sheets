import '../../../core/sample_data/sample_library.dart';
import '../../../core/values/values_edit.dart';

/// One batch edit from the Edit details panel. A null field leaves each
/// score's value alone; a list field's change adds values to every score
/// and takes values off every score, leaving the rest of each score's own.
class BatchEdit {
  const BatchEdit({
    this.composers,
    this.genres,
    this.tags,
    this.difficulty,
    this.rating,
  });

  final ValuesChange? composers;
  final ValuesChange? genres;
  final ValuesChange? tags;
  final int? difficulty;
  final int? rating;
}

/// Batch changes from the Scores popover, written to [Library.shared]
/// (deleted scores go to the Trash).
class ScoreEdits {
  Library get _library => Library.shared;

  /// [s] as the library has it now.
  Score of(Score s) => _library.tryById(s.id) ?? s;

  int rating(int id) => _library.tryById(id)?.rating ?? 0;

  int difficulty(int id) => _library.tryById(id)?.difficulty ?? 0;

  /// [all] as the library has them, trashed scores left out.
  List<Score> visible(List<Score> all) => [
    for (final s in all)
      if (!_library.isTrashed(s.id)) of(s),
  ];

  /// Applies [edit] to each of [ids].
  void apply(Iterable<int> ids, BatchEdit edit) {
    _library.updateAll([
      for (final id in ids)
        if (_library.tryById(id) case final s?)
          s.copyWith(
            composer: switch (edit.composers) {
              final c? => applyValuesChange(s.composers, c).join(', '),
              null => null,
            },
            era: switch (edit.genres) {
              final c? => applyValuesChange(s.genres, c).join(', '),
              null => null,
            },
            tags: switch (edit.tags) {
              final c? => applyValuesChange(s.tags, c),
              null => null,
            },
            rating: edit.rating,
            difficulty: edit.difficulty,
          ),
    ]);
  }
}

/// The value every one of [values] shares, or null when they differ.
T? common<T>(Iterable<T> values) {
  final set = values.toSet();
  return set.length == 1 ? set.first : null;
}
