import '../../../core/library/library.dart';
import '../../../core/models/score.dart';
import '../../../core/storage/app_storage.dart';
import 'button_action.dart';

/// An "open score" setting: which score ([ref]) and the 0-based page.
/// [ref] is the score's uid, the same on every device.
typedef ScoreAt = ({String ref, int page});

/// Reads [ButtonAction.openScore]'s setting, "uid:page" (page 1-based).
ScoreAt? parseScoreAt(String value) {
  final parts = value.split(':');
  final ref = parts.first.trim();
  if (ref.isEmpty) return null;
  final page = parts.length > 1 ? int.tryParse(parts[1]) ?? 1 : 1;
  return (ref: ref, page: (page - 1).clamp(0, 99999));
}

String formatScoreAt(String uid, int page) => '$uid:${page + 1}';

/// The score [at] names, if the library has it.
Score? scoreNamed(ScoreAt? at) =>
    at == null ? null : Library.shared.scoreByUid(at.ref);

/// Saved marks ([marks], as JSON) with each "open score" button's score
/// renamed by [rename]. The same map when nothing changes.
Map<String, Object?> renameButtonScores(
  Map<String, Object?> marks,
  String Function(String ref) rename,
) {
  final buttons = marks['buttons'];
  if (buttons is! List) return marks;
  var changed = false;
  final out = <Object?>[];
  for (final b in buttons) {
    final value = b is Map && b['action'] == ButtonAction.openScore.name
        ? b['value']
        : null;
    final at = value is String ? parseScoreAt(value) : null;
    if (at == null || rename(at.ref) == at.ref) {
      out.add(b);
      continue;
    }
    changed = true;
    out.add({...b as Map, 'value': formatScoreAt(rename(at.ref), at.page)});
  }
  return changed ? {...marks, 'buttons': out} : marks;
}

/// Rewrites the saved buttons that open a score by [rename]
/// ([renameButtonScores]). Doesn't touch marks already loaded.
void renameSavedButtonScores(String Function(String ref) rename) {
  for (final id in AppStorage.scoresWithMarks(ButtonAction.openScore.name)) {
    final marks = AppStorage.read('marks/$id');
    if (marks == null) continue;
    final now = renameButtonScores(marks, rename);
    if (!identical(now, marks)) AppStorage.write('marks/$id', now);
  }
}
