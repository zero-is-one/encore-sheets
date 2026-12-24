import 'package:intl/intl.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/models/score_section.dart';
import '../engine/merge_asker.dart';
import '../model/canonical.dart';
import '../model/snapshot.dart';
import '../model/sync_plan.dart';

/// One line of the merge table: what it is, and each side's value in words.
typedef MergeRow = ({String label, String here, String there});

/// The side whose version changed first, when both dates are known.
SyncSide? olderSide(MergeQuestion q) {
  final here = q.hereAt;
  final there = q.thereAt;
  if (here == null || there == null || here == there) return null;
  return here.isBefore(there) ? SyncSide.here : SyncSide.there;
}

/// The rows of the merge table for [q]: when each side last changed it,
/// then only the fields that differ, each with a label and its value in
/// words. Fields without a known label are left out.
List<MergeRow> mergeRows(AppLocalizations l10n, MergeQuestion q) {
  final rows = <MergeRow>[
    (
      label: l10n.syncMergeRowChanged,
      here: _changed(l10n, q, SyncSide.here),
      there: _changed(l10n, q, SyncSide.there),
    ),
  ];
  switch (q.kind) {
    case QuestionKind.onlyOne || QuestionKind.deleted:
      final a = q.here is SideScore ? q.here! as SideScore : null;
      final b = q.there is SideScore ? q.there! as SideScore : null;
      if (a == null && b == null) break;
      rows
        ..add((
          label: l10n.detailsFieldTitle,
          here: a?.title ?? l10n.commonNone,
          there: b?.title ?? l10n.commonNone,
        ))
        ..add((
          label: l10n.syncMergeRowPages,
          here: _pages(l10n, a),
          there: _pages(l10n, b),
        ));
    case QuestionKind.group || QuestionKind.groupOnlyOne:
      final a = q.here is SideGroup ? q.here! as SideGroup : null;
      final b = q.there is SideGroup ? q.there! as SideGroup : null;
      rows.addAll(_groupRows(l10n, a, b));
    case QuestionKind.section:
      final a = q.here is SectionValue ? (q.here! as SectionValue).data : null;
      final b = q.there is SectionValue
          ? (q.there! as SectionValue).data
          : null;
      final section = q.section ?? ScoreSection.details;
      if (section == ScoreSection.annotations) {
        rows.add((
          label: l10n.syncMergeRowInk,
          here: _ink(l10n, a),
          there: _ink(l10n, b),
        ));
        break;
      }
      final fields = _fieldRows(l10n, section, a, b);
      rows.addAll(
        fields.isNotEmpty
            ? fields
            : [
                (
                  label: l10n.syncMergeRowOther,
                  here: a == null ? l10n.commonNone : l10n.syncMergeDifferent,
                  there: b == null ? l10n.commonNone : l10n.syncMergeDifferent,
                ),
              ],
      );
  }
  return rows;
}

/// What differs between setlists, libraries or blank papers [a] and [b]:
/// the fields with a label, and one row for all the others.
List<MergeRow> _groupRows(AppLocalizations l10n, SideGroup? a, SideGroup? b) {
  final labels = {
    'name': l10n.syncMergeRowName,
    'entries': l10n.syncMergeRowScores,
    'meta': l10n.importOtherCategoryLabel,
    'folder': l10n.setlistFilterFolder,
    'notes': l10n.syncOptNotes,
    'categories': l10n.categoriesTitle,
    'pages': l10n.syncMergeRowPages,
    'pdf': l10n.syncMergeRowPdf,
  };
  Object? value(SideGroup? g, String key) => switch (key) {
    'name' => g?.name,
    // By score: a renamed one is still the same entry.
    'entries' => [
      for (final e in g?.entries ?? const <Map<String, Object?>>[]) e['u'] ?? e,
    ],
    _ => g?.data[key],
  };
  bool differs(String key) {
    final (x, y) = (value(a, key), value(b, key));
    return !_same(x, y) && contentKey(x) != contentKey(y);
  }

  String words(SideGroup? g, String key) => switch (key) {
    'entries' => _entries(l10n, g),
    'categories' when !_isEmpty(value(g, key)) => [
      for (final c in (g?.data[key] as List?) ?? const [])
        if (c is Map) '${c['name'] ?? ''}',
    ].join(', '),
    _ => _words(l10n, key, value(g, key)),
  };
  final rows = <MergeRow>[];
  for (final e in labels.entries) {
    if (!differs(e.key)) continue;
    final (x, y) = (words(a, e.key), words(b, e.key));
    final same = x == y;
    rows.add((
      label: e.value,
      // The same in words: only that they differ.
      here: same ? l10n.syncMergeDifferent : x,
      there: same ? l10n.syncMergeDifferent : y,
    ));
  }
  // The order of the setlist folders is never asked about.
  final others = {...?a?.data.keys, ...?b?.data.keys}
    ..removeAll(labels.keys)
    ..remove(libraryFoldersKey);
  if (a != null && b != null && others.any(differs)) {
    rows.add((
      label: l10n.syncMergeRowOther,
      here: l10n.syncMergeDifferent,
      there: l10n.syncMergeDifferent,
    ));
  }
  return rows;
}

String _changed(AppLocalizations l10n, MergeQuestion q, SyncSide side) {
  final mine = side == SyncSide.here ? q.here : q.there;
  final at = side == SyncSide.here ? q.hereAt : q.thereAt;
  final when = at == null
      ? null
      : DateFormat.yMMMd(l10n.localeName).add_Hm().format(at.toLocal());
  if (mine == null) {
    final deleted =
        q.kind == QuestionKind.onlyOne || q.kind == QuestionKind.deleted;
    if (deleted && when != null) return l10n.syncMergeDeletedOn(when);
    return l10n.syncMergeDoesntHave;
  }
  return when ?? l10n.syncMergeUnknown;
}

String _pages(AppLocalizations l10n, SideScore? s) {
  final pages = (s?.sections[ScoreSection.document]?.data as Map?)?['pages'];
  return pages is int ? l10n.commonPageCount(pages) : l10n.commonNone;
}

String _entries(AppLocalizations l10n, SideGroup? g) {
  if (g == null) return l10n.commonNone;
  final entries = (g.data['entries'] as List?) ?? const [];
  if (entries.isEmpty) return l10n.commonNone;
  return _listed(l10n, l10n.commonScoreCount(entries.length), [
    for (final e in entries)
      if (e is Map) '${e['t'] ?? e['n'] ?? ''}',
  ]);
}

/// Ink: how many marks on how many pages.
String _ink(AppLocalizations l10n, Object? data) {
  if (data is! Map) return l10n.commonNone;
  var pages = 0;
  var items = 0;
  for (final e in data.entries) {
    // Not the score's layers.
    if (int.tryParse('${e.key}') == null) continue;
    if (e.value is List && (e.value as List).isNotEmpty) {
      pages++;
      items += (e.value as List).length;
    }
  }
  return items == 0 ? l10n.commonNone : l10n.syncMergeInk(items, pages);
}

/// The fields of each part that have a label, by their path in the data
/// ("marks.links": the links in the details' marks).
Map<String, String> _labels(AppLocalizations l10n, ScoreSection s) =>
    switch (s) {
      ScoreSection.details => {
        'title': l10n.detailsFieldTitle,
        'composer': l10n.detailsFieldComposers,
        'era': l10n.detailsFieldGenres,
        'tags': l10n.detailsFieldTags,
        'categories': l10n.categoriesTitle,
        'key': l10n.detailsFieldKey,
        'rating': l10n.detailsFieldRating,
        'difficulty': l10n.detailsFieldDifficulty,
        'seconds': l10n.detailsFieldDuration,
        'marks.bookmarks': l10n.toolbarBookmarks,
        'marks.links': l10n.syncMergeRowLinks,
        'marks.buttons': l10n.syncMergeRowButtons,
        'marks.notes': l10n.practiceToolNotes,
        'practice.metronome': l10n.practiceToolMetronome,
        'practice.tuner': l10n.practiceToolTuner,
      },
      ScoreSection.document => {
        'pages': l10n.syncMergeRowPages,
        'pdf': l10n.syncMergeRowPdf,
      },
      ScoreSection.groups => {'libraries': l10n.detailsSectionLibraries},
      ScoreSection.display => {'parts': l10n.displayTitle},
      ScoreSection.midi => {
        'output': l10n.detailsMidiOutput,
        'messages': l10n.syncMergeRowMidiOnOpen,
        'trigger': l10n.syncMergeRowMidiTrigger,
      },
      ScoreSection.audio => {
        'name': l10n.syncMergeRowAudio,
        'ms': l10n.detailsFieldDuration,
        'cues': l10n.syncMergeRowCues,
      },
      ScoreSection.annotations => const {},
    };

List<MergeRow> _fieldRows(
  AppLocalizations l10n,
  ScoreSection section,
  Object? a,
  Object? b,
) => [
  for (final e in _labels(l10n, section).entries)
    if (_at(a, e.key) case final x when !_same(x, _at(b, e.key)))
      (
        label: e.value,
        here: _words(l10n, e.key, x),
        there: _words(l10n, e.key, _at(b, e.key)),
      ),
];

Object? _at(Object? data, String path) {
  Object? v = data;
  for (final k in path.split('.')) {
    if (v is! Map) return null;
    v = v[k];
  }
  return v;
}

bool _same(Object? a, Object? b) =>
    (_isEmpty(a) && _isEmpty(b)) || '$a' == '$b';

bool _isEmpty(Object? v) => switch (v) {
  null => true,
  final String s => s.trim().isEmpty,
  final List<Object?> l => l.isEmpty,
  final Map<Object?, Object?> m => m.isEmpty,
  _ => false,
};

/// [v], the value of field [path], in words.
String _words(AppLocalizations l10n, String path, Object? v) {
  if (_isEmpty(v)) return l10n.commonNone;
  final n = switch (v) {
    final List<Object?> l => l.length,
    final Map<Object?, Object?> m => m.length,
    _ => 0,
  };
  List<String> names(String key) => [
    for (final e in v! as List)
      if (e is Map && '${e[key] ?? ''}'.trim().isNotEmpty) '${e[key]}',
  ];
  return switch (path) {
    'tags' => _listed(l10n, l10n.syncMergeTagCount(n), [
      for (final t in v! as List) '$t',
    ]),
    'categories' => l10n.syncMergeValueCount(
      (v! as Map).values.fold(0, (s, e) => s + (e is List ? e.length : 0)),
    ),
    'libraries' => l10n.syncMergeLibraryCount(n),
    'marks.bookmarks' => _listed(
      l10n,
      l10n.syncMergeBookmarkCount(n),
      names('title'),
    ),
    'marks.links' => _listed(l10n, l10n.syncMergeLinkCount(n), names('label')),
    'marks.buttons' => _listed(
      l10n,
      l10n.syncMergeButtonCount(n),
      names('label'),
    ),
    'marks.notes' => _listed(l10n, l10n.syncMergeNoteCount(n), names('text')),
    'messages' => l10n.syncMergeMessageCount(n),
    'cues' => l10n.syncMergeCueCount(n),
    'parts' => l10n.syncMergeSettingCount(n),
    'rating' || 'difficulty' when v == 0 => l10n.commonNone,
    'rating' when v is int => l10n.syncMergeStars(v),
    'difficulty' when v is int => l10n.syncMergeDifficulty(v),
    'seconds' when v is int => _clock(v),
    'ms' when v is int => _clock(v ~/ 1000),
    'pages' when v is int => l10n.commonPageCount(v),
    'pdf' => _size(l10n, v),
    'practice.metronome' ||
    'practice.tuner' ||
    'trigger' => l10n.syncMergeSetUp,
    _ when v is String => v.length > 60 ? '${v.substring(0, 57)}…' : v,
    _ => l10n.syncMergeSetUp,
  };
}

/// "3 tags: Piano, Recital, Impressionist" (the first few names).
String _listed(AppLocalizations l10n, String count, List<String> names) {
  if (names.isEmpty) return count;
  final shown = names.take(4).join(', ');
  return l10n.syncMergeListed(count, names.length > 4 ? '$shown, …' : shown);
}

String _clock(int seconds) {
  final m = seconds ~/ 60;
  final s = (seconds % 60).toString().padLeft(2, '0');
  return '$m:$s';
}

String _size(AppLocalizations l10n, Object? v) {
  final bytes = v is Map ? FileRef.fromJson(v.cast()).size : 0;
  if (bytes <= 0) return l10n.syncMergeSetUp;
  final mb = bytes / (1024 * 1024);
  return l10n.syncMergeFileSize(
    mb >= 1
        ? NumberFormat('0.0', l10n.localeName).format(mb)
        : NumberFormat('0.00', l10n.localeName).format(mb),
  );
}
