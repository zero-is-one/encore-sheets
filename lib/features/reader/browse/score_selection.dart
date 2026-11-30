import '../../../core/sample_data/sample_library.dart';

/// One batch edit from the Edit details panel. A null field leaves each
/// score's value alone.
class BatchEdit {
  const BatchEdit({
    this.composer,
    this.era,
    this.tags,
    this.appendTags = true,
    this.difficulty,
    this.rating,
  });

  final String? composer;
  final String? era;
  final List<String>? tags;

  /// Adds [tags] to each score's own; otherwise they replace them.
  final bool appendTags;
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

  /// Moves [ids] to the Trash (Tools › Trash recovers them).
  void delete(Iterable<int> ids) => _library.trashScores(ids);

  /// Applies [edit] to each of [ids].
  void apply(Iterable<int> ids, BatchEdit edit) {
    _library.updateAll([
      for (final id in ids)
        if (_library.tryById(id) case final s?)
          s.copyWith(
            composer: edit.composer,
            era: edit.era,
            tags: switch (edit.tags) {
              null => null,
              final tags when edit.appendTags => [
                ...s.tags,
                for (final t in tags)
                  if (!s.tags.contains(t)) t,
              ],
              final tags => tags,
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
