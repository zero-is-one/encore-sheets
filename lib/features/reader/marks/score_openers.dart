import 'dart:convert';

import '../../../core/library/library.dart';
import '../../../core/storage/app_storage.dart';
import '../../sync/local/section_stamper.dart';
import 'button_score.dart';
import 'score_marks.dart';
import 'score_marks_json.dart';

/// Where a page went that was at 0-based [page]; null when it's gone.
typedef PageMove = int? Function(int page);

/// The move of a page edit that lists, for each new page, the old one it
/// shows ([order], see [ScoreMarks.remapPages]).
PageMove pageMove(List<int?> order) {
  final to = <int, int>{};
  for (final (i, from) in order.indexed) {
    if (from != null) to.putIfAbsent(from, () => i);
  }
  return (page) => to[page];
}

/// Pages moved in the scores [moves] names (by uid): the "open score"
/// buttons to them, in every score, follow their page. One to a page that
/// went stays put.
void moveOpeners(Map<String, PageMove> moves) {
  if (moves.isEmpty) return;
  _retarget((at) => moves[at.ref]?.call(at.page) ?? at.page);
}

/// Sets the page of each "open score" button to [page].
void _retarget(int Function(ScoreAt at) page) {
  for (final id in AppStorage.scoresWithMarks(ButtonAction.openScore.name)) {
    // Only marks to change are loaded.
    final saved = AppStorage.read('marks/$id')?['buttons'];
    if (saved is! List) continue;
    if (!saved.any((b) => _at(b) != null && page(_at(b)!) != _at(b)!.page)) {
      continue;
    }
    final marks = ScoreMarks.of(id);
    for (final b in marks.buttons) {
      if (b.action != ButtonAction.openScore) continue;
      if (parseScoreAt(b.value) case final at?) {
        b.value = formatScoreAt(at.ref, page(at));
      }
    }
    _save(marks);
  }
}

/// Saves [marks] without dating them: following a page is no edit, and
/// mustn't win over one made to that score on another device.
void _save(ScoreMarks marks) => SectionStamper.quietlySync(marks.changed);

/// What saved button [b] opens, if that's a score.
ScoreAt? _at(Object? b) =>
    b is Map && b['action'] == ButtonAction.openScore.name
    ? parseScoreAt(b['value'] as String? ?? '')
    : null;

/// The buttons, in other scores, that open one of the scores [uids]: each
/// with its score's uid. For [restoreOpeners].
List<Object?> openersOf(Set<String> uids) => [
  for (final id in AppStorage.scoresWithMarks(ButtonAction.openScore.name))
    if (Library.shared.tryById(id) case final holder?
        when !uids.contains(holder.uid))
      if (AppStorage.read('marks/$id')?['buttons'] case final List<Object?> all)
        for (final b in all)
          if (uids.contains(_at(b)?.ref)) {'score': holder.uid, 'button': b},
];

/// The buttons in [marks], score [uid]'s own, that open a score. For
/// [restoreOpeners].
List<Object?> openersIn(String uid, ScoreMarks marks) => [
  for (final b in (marksToJson(marks)['buttons'] as List?) ?? const [])
    if (_at(b) != null) {'score': uid, 'button': b},
];

/// Has the buttons in [openers] open the page they did then, as that score's
/// pages are back. One deleted or set to another score since is left alone.
void restoreOpeners(List<Object?> openers) {
  final byScore = <String, List<Map<Object?, Object?>>>{};
  for (final o in openers.cast<Map<Object?, Object?>>()) {
    (byScore[o['score']! as String] ??= []).add(o['button']! as Map);
  }
  for (final MapEntry(key: uid, value: was) in byScore.entries) {
    final holder = Library.shared.scoreByUid(uid);
    if (holder == null) continue;
    final marks = ScoreMarks.of(holder.id);
    final now = (marksToJson(marks)['buttons'] as List?) ?? const [];
    var changed = false;
    for (final (i, b) in now.indexed) {
      final at = was.indexWhere((w) => _said(w) == _said(b));
      if (at < 0) continue;
      final value = was.removeAt(at)['value']! as String;
      if (marks.buttons[i].value == value) continue;
      marks.buttons[i].value = value;
      changed = true;
    }
    if (changed) _save(marks);
  }
}

/// Saved button [b] as text, to know it again: without the page it opens,
/// and the one it's on, as that score's pages may have moved too.
String? _said(Object? b) => _at(b) == null
    ? null
    : jsonEncode({...b! as Map, 'value': _at(b)!.ref, 'page': null});
