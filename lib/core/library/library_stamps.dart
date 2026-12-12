part of 'library.dart';

/// Score fields kept on each device: they never sync and an edit to them
/// dates no part of the score.
const localScoreFields = {
  'id',
  'file',
  'openedAt',
  'annotated',
  'uid',
  'updatedAt',
  'edited',
};

/// Score fields that belong to [ScoreSection.document]: the page count,
/// and for an item which pages of which score it shows.
const documentScoreFields = {'pages', 'parent', 'from', 'to'};

/// What of [s]'s own fields belongs to [ScoreSection.details]: everything
/// but the local fields, its libraries ([ScoreSection.groups]) and the
/// [documentScoreFields].
Map<String, Object?> scoreDetailsJson(Score s) => {
  for (final e in s.toJson().entries)
    if (!localScoreFields.contains(e.key) &&
        !documentScoreFields.contains(e.key) &&
        e.key != 'libraries')
      e.key: e.value,
};

/// The parts of a score that differ between [before] and [after], counting
/// only its own fields (marks, ink and the rest are dated as they save).
Set<ScoreSection> changedSections(Score before, Score after) => {
  if (!_sameList(before.libraries, after.libraries)) ScoreSection.groups,
  if (before.pages != after.pages ||
      before.parent != after.parent ||
      before.from != after.from ||
      before.to != after.to)
    ScoreSection.document,
  if (!_sameJson(scoreDetailsJson(before), scoreDetailsJson(after)))
    ScoreSection.details,
};

bool _sameList(List<String> a, List<String> b) =>
    a.length == b.length && a.indexed.every((e) => b[e.$1] == e.$2);

bool _sameJson(Map<String, Object?> a, Map<String, Object?> b) =>
    a.length == b.length &&
    a.entries.every((e) => b.containsKey(e.key) && _same(e.value, b[e.key]));

bool _same(Object? a, Object? b) => switch ((a, b)) {
  (final List<Object?> x, final List<Object?> y) =>
    x.length == y.length && x.indexed.every((e) => _same(e.$2, y[e.$1])),
  (final Map<String, Object?> x, final Map<String, Object?> y) => _sameJson(
    x,
    y,
  ),
  _ => a == b,
};

/// Dating parts of scores as they're saved elsewhere (marks, ink, MIDI…).
extension LibraryStamps on Library {
  /// Sets [sections] of score [id] as changed [at] (now if not given),
  /// saving soon. Doesn't notify: nothing on screen shows these times.
  void stampSections(int id, Iterable<ScoreSection> sections, [DateTime? at]) {
    final list = sections.toList();
    final score = _live(id);
    if (list.isEmpty || score == null) return;
    final when = at ?? DateTime.now();
    _replace(score.stamped(list, when));
    if (list.contains(ScoreSection.document)) Library.documentChanged?.call(id);
    if (_batchDepth > 0) {
      _batchChanged = true;
      return;
    }
    _store?.schedule(this);
  }
}
