import 'dart:math';

import '../../../core/models/score_section.dart';
import '../../../core/values/value_match.dart' show foldValue;
import '../model/item_record.dart';
import '../model/snapshot.dart';
import '../model/sync_plan.dart';
import 'items/group_items.dart';
import 'items/page_layout.dart';
import 'items/score_items.dart';
import 'snapshot_ops.dart' show goneOf, groupsOf;

/// The rows a library's records are kept in: one per score, setlist,
/// library or paper, by [scoreKey] or [groupKey].
typedef RecordRows = Map<String, Map<String, Object?>>;

/// Rows to keep instead of those before; null for one to forget.
typedef RowChanges = Map<String, Map<String, Object?>?>;

String scoreKey(String uid) => 'score/$uid';
String groupKey(GroupKind kind, String uid) => '${kind.name}/$uid';

/// The row with the entries the user took out of setlist [uid] since it was
/// last dated: only read here, it's no record.
String removalsKey(String uid) => 'removals/$uid';

/// Where a row keeps which file the score had ([FileRef]), for when that's
/// missing: it's still the same score.
const _pdf = 'pdf', _track = 'track';

/// Where a piece's row keeps which book it's from, also once it's erased.
const _book = 'of';

int millisOf(DateTime at) => at.toUtc().millisecondsSinceEpoch;
DateTime dateOf(int millis) =>
    DateTime.fromMillisecondsSinceEpoch(millis, isUtc: true);

/// Brings the records of everything in [snap] up to date with what's there
/// now, from the [rows] kept, and puts them in it. Returns the rows that
/// changed (null: nobody needs it any more). With [only], [snap] has just
/// those scores, and rows of others stay.
///
/// Without [rows], it only fills in what has no records: a library written
/// by an older version of the app, with nothing but the date of each part.
RowChanges dateSnapshot(Snapshot snap, {RecordRows? rows, Set<String>? only}) =>
    _Dating(snap, rows, only).run();

class _Dating {
  _Dating(this.snap, this.rows, this.only);

  final Snapshot snap;
  final RecordRows? rows;
  final Set<String>? only;
  final RowChanges changed = {};

  RowChanges run() {
    for (final uid in snap.scores.keys.toList()) {
      snap.scores[uid] = _withFiles(snap.scores[uid]!);
    }
    for (final uid in snap.trashed.keys.toList()) {
      snap.trashed[uid] = _withFiles(snap.trashed[uid]!);
    }
    final books = {...snap.trashed, ...snap.scores};
    for (final uid in snap.scores.keys.toList()) {
      snap.scores[uid] = _score(snap.scores[uid]!, books);
    }
    _gone(
      scoreKey,
      snap.goneScores,
      (uid) => switch (snap.trashed[uid]) {
        null => null,
        final s => snap.trashed[uid] = _score(s, books, inTrash: true),
      },
    );
    for (final kind in GroupKind.values) {
      final groups = groupsOf(snap, kind);
      for (final uid in groups.keys.toList()) {
        groups[uid] = _group(kind, groups[uid]!);
      }
      _gone((uid) => groupKey(kind, uid), goneOf(snap, kind), (_) => null);
    }
    if (rows != null && only == null) {
      for (final key in rows!.keys) {
        if (key.startsWith(removalsKey(''))) continue;
        final uid = key.substring(key.indexOf('/') + 1);
        final known = key.startsWith('score/')
            ? snap.scores.containsKey(uid) || snap.goneScores.containsKey(uid)
            : GroupKind.values.any(
                (k) =>
                    key == groupKey(k, uid) &&
                    (groupsOf(snap, k).containsKey(uid) ||
                        goneOf(snap, k).containsKey(uid)),
              );
        if (!known) changed[key] = null;
      }
    }
    return changed;
  }

  /// [s] naming the files it had where they're missing now.
  SideScore _withFiles(SideScore s) {
    final row = rows?[scoreKey(s.uid)];
    if (row == null) return s;
    final parts = {...s.sections};
    for (final (section, key, name) in const [
      (ScoreSection.document, 'pdf', _pdf),
      (ScoreSection.audio, 'file', _track),
    ]) {
      final v = parts[section];
      final d = v?.data;
      if (d is! Map || d[key] != null || d[missingFile] != null) continue;
      if (d['item'] != null || d['asset'] != null) continue;
      if (row[name] case final ref?) {
        parts[section] = SectionValue(
          at: v!.at,
          data: {...d.cast<String, Object?>(), missingFile: ref},
          by: v.by,
        );
      }
    }
    return s.copyWith(sections: parts);
  }

  SideScore _score(
    SideScore s,
    Map<String, SideScore> books, {
    bool inTrash = false,
  }) {
    if (rows == null && s.records != null) {
      // An earlier version of the app keeps no order of the links.
      return s.records!.containsKey(linksOrder) || !_hasLinks(s)
          ? s
          : redated(s, books);
    }
    final key = scoreKey(s.uid);
    final row = rows?[key];
    final old = recordsFromJson(row);
    final items = itemsOf(s, layoutOf(s, books));
    int at(String name) => switch (s.sections[sectionOf(name)]) {
      null => 0,
      final v => millisOf(v.at),
    };
    var records = dated(items, old, at, forget: _nobodyRemoved);
    if (!inTrash) {
      records = _alive(records, s.sections[ScoreSection.display]?.at);
    }
    _keep(key, records, old, _filesOf(s));
    return s.copyWith(records: records);
  }

  static bool _hasLinks(SideScore s) =>
      switch (s.sections[ScoreSection.details]?.data) {
        {'marks': {'links': [_, ...]}} => true,
        _ => false,
      };

  SideGroup _group(GroupKind kind, SideGroup g) {
    if (rows == null && g.records != null) return g;
    final key = groupKey(kind, g.uid);
    final old = recordsFromJson(rows?[key]);
    final items = itemsOfGroup(kind, g);
    final records = _alive(
      dated(
        items,
        old,
        (name) => millisOf(groupItemAt(g, name)),
        forget: (name, was) =>
            !(rows?[removalsKey(g.uid)]?.containsKey(name) ?? false) &&
            _leftWithOthers(name, was, items),
      ),
      g.recovered,
    );
    _keep(key, records, old, const {});
    return g.copyWith(records: records);
  }

  /// Being in a library that was deleted, or having a value its category
  /// lost, isn't taken back by anyone.
  bool _nobodyRemoved(String name, ItemRecord was) {
    if (name.startsWith(libraryItem)) {
      return !snap.libraries.containsKey(name.substring(libraryItem.length));
    }
    if (name.startsWith(valueItem)) {
      return !_listed.contains(name.substring(valueItem.length));
    }
    return false;
  }

  /// Every value of every category, as "category/value".
  late final Set<String> _listed = {
    for (final l in snap.libraries.values)
      for (final c in (l.data['categories'] as List?) ?? const [])
        if (c is Map)
          for (final v in (c['values'] as List?) ?? const [])
            '${c['uid']}/${foldValue('$v')}',
  };

  /// What went from a group only because what it's about did.
  bool _leftWithOthers(String name, ItemRecord was, Items items) {
    if (name.startsWith(entryItem)) {
      final uid = name.substring(entryItem.length).split('#').first;
      return !snap.scores.containsKey(uid) && !snap.trashed.containsKey(uid);
    }
    if (name == '${fieldItem}library') {
      return snap.goneLibraries.keys.any((l) => fingerprintOf(l) == was.fp);
    }
    if (name.startsWith(listedItem)) {
      final category = name.substring(listedItem.length).split('/').first;
      return !items.containsKey('$categoryItem$category');
    }
    if (name.startsWith('${placeItem}s:')) {
      return !snap.setlists.containsKey(name.substring(placeItem.length + 2));
    }
    return false;
  }

  /// [records] of something that's there: it came back if it was deleted
  /// before, by a sync or by the user ([recovered]).
  static Records _alive(Records records, DateTime? recovered) {
    final was = records[existsItem];
    final back = recovered == null ? 0 : millisOf(recovered);
    if (was == null && recovered == null) return records;
    if (was != null && !was.gone && back <= was.at) return records;
    return {
      ...records,
      existsItem: ItemRecord(
        fp: '1',
        at: max(back, was == null || !was.gone ? 0 : was.at + 1),
      ),
    };
  }

  /// Dates each deletion in [gone] after everything known of what was
  /// deleted, also when a clock was ahead.
  void _gone(
    String Function(String uid) keyOf,
    Map<String, DateTime> gone,
    SideScore? Function(String uid) trashed,
  ) {
    for (final uid in gone.keys.toList()) {
      final key = keyOf(uid);
      final kept = trashed(uid)?.records;
      final book = snap.trashed[uid]?.parent ?? '';
      final of = book.isNotEmpty ? book : rows?[key]?[_book];
      if (of is String) snap.bookOf[uid] = of;
      if (rows == null) continue;
      if (only != null && !only!.contains(uid)) continue;
      final old = recordsFromJson(rows![key]) ?? const <String, ItemRecord>{};
      final was = old[existsItem];
      final at = max(
        millisOf(gone[uid]!),
        was != null && was.gone
            ? was.at
            : latestOf(old) + (old.isEmpty ? 0 : 1),
      );
      if (at > millisOf(gone[uid]!)) gone[uid] = dateOf(at);
      _keep(
        key,
        {...?kept, existsItem: ItemRecord(fp: '', at: at)},
        old,
        {_pdf: ?rows![key]?[_pdf], _track: ?rows![key]?[_track], _book: ?of},
      );
    }
  }

  void _keep(
    String key,
    Records records,
    Records? old,
    Map<String, Object?> files,
  ) {
    if (rows == null) return;
    final row = rows![key];
    bool sameFile(String name) =>
        fingerprintOf(row?[name]) == fingerprintOf(files[name]);
    if (old != null &&
        sameRecords(records, old) &&
        sameFile(_pdf) &&
        sameFile(_track) &&
        row?[_book] == files[_book]) {
      return;
    }
    changed[key] = {...recordsToJson(records), ...files};
  }
}

/// Which files [s] has or is missing and the book it's from, as a row keeps
/// them.
Map<String, Object?> _filesOf(SideScore s) {
  FileRef? file(ScoreSection section, String name) {
    final d = s.sections[section]?.data;
    return FileRef.inData(d, name) ?? FileRef.inData(d, missingFile);
  }

  return {
    _pdf: ?file(ScoreSection.document, 'pdf')?.toJson(),
    _track: ?file(ScoreSection.audio, 'file')?.toJson(),
    if (s.isItem) _book: s.parent,
  };
}

/// The rows to keep now that [plan]'s changes were made: [now] is what's
/// there since ([dateSnapshot] was given the same [rows], and made of them
/// [dated]), at least of what it touched.
RowChanges landing(
  SidePlan plan,
  Snapshot now,
  RecordRows rows, {
  RowChanges dated = const {},
}) {
  final out = <String, Map<String, Object?>?>{
    // That it was deleted, at once: recovered before the next sync, it's
    // seen to be back.
    for (final op in plan.ops)
      if (op is TrashScore && now.goneScores.containsKey(op.uid))
        if (dated[scoreKey(op.uid)] case final row?)
          scoreKey(op.uid): {
            // What's in it wasn't read: that stays as it was.
            ...?rows[scoreKey(op.uid)],
            ...recordsToJson({
              ...?recordsFromJson(rows[scoreKey(op.uid)]),
              existsItem: recordsFromJson(row)![existsItem]!,
            }),
          },
    for (final MapEntry(key: uid, value: at) in plan.deleted.entries)
      if (now.goneScores.containsKey(uid))
        scoreKey(uid): {
          ...?rows[scoreKey(uid)],
          ...recordsToJson({
            ...?recordsFromJson(rows[scoreKey(uid)]),
            existsItem: ItemRecord(fp: '', at: millisOf(at)),
          }),
        },
  };
  final touched = {
    for (final op in plan.ops)
      ...switch (op) {
        PutScore(:final score) => [scoreKey(score.uid)],
        PutGroup(:final kind, :final group) => [groupKey(kind, group.uid)],
        _ => const <String>[],
      },
  };
  for (final MapEntry(:key, value: planned) in plan.records.entries) {
    final cut = key.indexOf('/');
    final uid = key.substring(cut + 1);
    final kind = GroupKind.values.asNameMap()[key.substring(0, cut)];
    final row = rows[key];
    final score = kind == null ? now.scores[uid] : null;
    final has = kind == null
        ? score?.records
        : groupsOf(now, kind)[uid]?.records;
    // One that couldn't be added.
    if (has == null && touched.contains(key)) continue;
    out[key] = {
      ...recordsToJson(
        has == null || !touched.contains(key)
            ? planned
            : landed(planned: planned, before: recordsFromJson(row), now: has),
      ),
      if (score != null)
        ..._filesOf(score)
      else ...{
        _pdf: ?row?[_pdf],
        _track: ?row?[_track],
        _book: ?row?[_book],
      },
    };
  }
  return out;
}

/// [s], changed by hand where its records are, with those brought up to
/// date. [books]: the scores it may be a piece of.
SideScore redated(SideScore s, Map<String, SideScore> books) =>
    s.records == null
    ? s
    : s.copyWith(
        records: dated(
          itemsOf(s, layoutOf(s, books)),
          s.records,
          (name) => switch (s.sections[sectionOf(name)]) {
            null => 0,
            final v => millisOf(v.at),
          },
        ),
      );

/// As [redated], for a group.
SideGroup redatedGroup(GroupKind kind, SideGroup g) => g.records == null
    ? g
    : g.copyWith(
        records: dated(
          itemsOfGroup(kind, g),
          g.records,
          (name) => millisOf(groupItemAt(g, name)),
        ),
      );

/// Brings the records [s] has in line with what's in it, of all or only of
/// what [of] says (by [scoreKey] or [groupKey]). Put together again, some
/// items get another name: the second of two bookmarks "Solo" is the only
/// one once the first is gone. Its record under the old name would tell of
/// an item that isn't there.
void redateAll(Snapshot s, [bool Function(String key)? of]) {
  for (final x in s.scores.values.toList()) {
    if (of?.call(scoreKey(x.uid)) ?? true) {
      s.scores[x.uid] = redated(x, s.scores);
    }
  }
  for (final kind in GroupKind.values) {
    final groups = groupsOf(s, kind);
    for (final g in groups.values.toList()) {
      if (of?.call(groupKey(kind, g.uid)) ?? true) {
        groups[g.uid] = redatedGroup(kind, g);
      }
    }
  }
}

/// The records to keep of something a sync just changed: those it was to
/// get ([planned]) for each item that's as planned [now], and for the rest
/// what it had [before], so whatever didn't land is seen as it is.
Records landed({
  required Records planned,
  required Records? before,
  required Records now,
}) {
  final out = <String, ItemRecord>{};
  for (final name in {...planned.keys, ...?before?.keys}) {
    final plan = planned[name];
    if (plan != null && name == existsItem) {
      out[name] = plan;
      continue;
    }
    final is_ = now[name];
    final there = is_ == null || is_.gone ? '' : is_.fp;
    if (plan != null &&
        (isOrder(name) && is_?.order != null && plan.order != null
            ? sameArrangement(is_!.order!, plan.order!)
            : plan.fp == there)) {
      out[name] = plan;
    } else if (before?[name] case final was?) {
      if (plan == null && there.isEmpty) continue;
      out[name] = was;
    }
  }
  return out;
}

/// [records] for the items [now] that were [was], the same ones in the same
/// order under other names. What's told of items that are gone goes along
/// by [name].
Records renamed(
  Items was,
  Items now,
  Records records,
  String Function(String name) name,
) {
  final out = <String, ItemRecord>{};
  final names = now.keys.toList();
  for (final (i, e) in was.entries.indexed) {
    final r = records[e.key];
    if (r == null) continue;
    final value = now[names[i]];
    out[names[i]] = r.fp != fingerprintOf(e.value) && !isOrder(e.key)
        ? r
        : ItemRecord(
            fp: isOrder(e.key) ? r.fp : fingerprintOf(value),
            at: r.at,
            over: r.over,
            order: isOrder(e.key) ? (value! as List).cast() : null,
          );
  }
  for (final e in records.entries) {
    if (!was.containsKey(e.key)) out.putIfAbsent(name(e.key), () => e.value);
  }
  return out;
}
