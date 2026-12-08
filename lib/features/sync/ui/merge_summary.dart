import 'package:intl/intl.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/models/score_section.dart';
import '../engine/merge_asker.dart';
import '../model/snapshot.dart';
import '../model/sync_plan.dart';

/// Readable lines about one side's version in a merge question: what
/// differs from the other side, and when it changed.
List<String> mergeSummary(
  AppLocalizations l10n,
  MergeQuestion q,
  SyncSide side,
) {
  final mine = side == SyncSide.here ? q.here : q.there;
  final theirs = side == SyncSide.here ? q.there : q.here;
  final at = side == SyncSide.here ? q.hereAt : q.thereAt;
  final when = at == null
      ? null
      : DateFormat.yMMMd(l10n.localeName).add_Hm().format(at.toLocal());
  switch (q.kind) {
    case QuestionKind.onlyOne || QuestionKind.groupOnlyOne:
      if (mine == null) {
        return [
          if (q.kind == QuestionKind.onlyOne && when != null)
            l10n.syncMergeDeletedOn(when)
          else
            l10n.syncMergeDoesntHave,
        ];
      }
      return [
        l10n.syncMergeHas,
        if (when != null) l10n.syncMergeEdited(when),
        ..._content(l10n, mine, null),
      ];
    case QuestionKind.deleted:
      if (mine == null) {
        return [if (when != null) l10n.syncMergeDeletedOn(when)];
      }
      return [l10n.syncMergeHas, if (when != null) l10n.syncMergeEdited(when)];
    case QuestionKind.section || QuestionKind.group:
      return [
        if (when != null) l10n.syncMergeEdited(when),
        ..._content(l10n, mine, theirs, section: q.section),
      ];
  }
}

List<String> _content(
  AppLocalizations l10n,
  Object? v,
  Object? other, {
  ScoreSection? section,
}) {
  switch (v) {
    case SideGroup(:final data, :final name):
      final entries = (data['entries'] as List?) ?? const [];
      return [
        name,
        for (final (i, e) in entries.indexed)
          '${i + 1}. ${(e as Map)['t'] ?? e['n'] ?? ''}',
      ];
    case SideScore(:final title, :final sections):
      final pages = (sections[ScoreSection.document]?.data as Map?)?['pages'];
      return [title, if (pages != null) l10n.syncMergePages(pages as int)];
    case SectionValue(:final data):
      if (data == null) return [l10n.syncMergeEmpty];
      if (section == ScoreSection.annotations) return _ink(l10n, data);
      final o = other is SectionValue ? other.data : null;
      return _fields(data, o);
    default:
      return const [];
  }
}

/// Ink: how many items on how many pages.
List<String> _ink(AppLocalizations l10n, Object data) {
  if (data is! Map) return const [];
  var pages = 0;
  var items = 0;
  for (final e in data.entries) {
    if (e.value is List && (e.value as List).isNotEmpty) {
      pages++;
      items += (e.value as List).length;
    }
  }
  return [l10n.syncMergeInk(items, pages)];
}

/// The fields of [data] that differ from [other] ("key: value").
List<String> _fields(Object data, Object? other) {
  if (data is! Map) return ['$data'];
  final o = other is Map ? other : const <Object?, Object?>{};
  final out = <String>[];
  for (final e in data.entries) {
    if (_same(e.value, o[e.key])) continue;
    out.add('${e.key}: ${_short(e.value)}');
    if (out.length >= 12) break;
  }
  return out;
}

bool _same(Object? a, Object? b) => '$a' == '$b';

String _short(Object? v) {
  final s = switch (v) {
    final Map<Object?, Object?> m => '{${m.length}}',
    final List<Object?> l => '[${l.length}]',
    _ => '$v',
  };
  return s.length > 60 ? '${s.substring(0, 57)}…' : s;
}
