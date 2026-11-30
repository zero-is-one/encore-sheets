import '../../../core/sample_data/sample_library.dart';
import '../../trash/trash.dart';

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

/// The Scores popover's in-memory changes to the library: edited copies of
/// scores, ratings and difficulties (which [Score] doesn't carry), (deleted scores go to the [Trash]). Nothing is saved: the library is sample data.
class ScoreEdits {
  final Map<int, Score> _scores = {};
  final Map<int, int> _ratings = {};
  final Map<int, int> _difficulties = {};

  /// [s] with its edits.
  Score of(Score s) => _scores[s.id] ?? s;

  int rating(int id) => _ratings[id] ?? 0;

  int difficulty(int id) => _difficulties[id] ?? 0;

  /// [all] with edits applied and deleted scores left out.
  List<Score> visible(List<Score> all) => [
    for (final s in all)
      if (!Trash.shared.contains(s.id)) of(s),
  ];

  /// Moves [ids] to the Trash (Tools › Trash recovers them).
  void delete(Iterable<int> ids) =>
      Trash.shared.add([for (final id in ids) of(scoreById(id))]);

  /// Applies [edit] to each of [ids].
  void apply(Iterable<int> ids, BatchEdit edit) {
    for (final id in ids) {
      final s = of(scoreById(id));
      final tags = edit.tags;
      _scores[id] = _copy(
        s,
        composer: edit.composer,
        era: edit.era,
        tags: tags == null
            ? null
            : edit.appendTags
            ? [
                ...s.tags,
                for (final t in tags)
                  if (!s.tags.contains(t)) t,
              ]
            : tags,
      );
      if (edit.rating case final r?) _ratings[id] = r;
      if (edit.difficulty case final d?) _difficulties[id] = d;
    }
  }

  static Score _copy(
    Score s, {
    String? composer,
    String? era,
    List<String>? tags,
  }) => Score(
    id: s.id,
    title: s.title,
    subtitle: s.subtitle,
    composer: composer ?? s.composer,
    era: era ?? s.era,
    pages: s.pages,
    tags: tags ?? s.tags,
    cover: s.cover,
    lastOpened: s.lastOpened,
    favorite: s.favorite,
    annotated: s.annotated,
    open: s.open,
  );
}

/// The value every one of [values] shares, or null when they differ.
T? common<T>(Iterable<T> values) {
  final set = values.toSet();
  return set.length == 1 ? set.first : null;
}
