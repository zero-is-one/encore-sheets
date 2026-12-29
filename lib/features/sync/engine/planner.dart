// How sync decides what changes, and why.
//
// Every small part of the library (a title, a tag, a bookmark, one page of
// ink) is an item, settled on its own. Each library keeps, for every item,
// when it was last changed and which versions that replaced
// (item_record.dart), and takes that along to whatever it syncs with.
// Nothing is remembered about the other side.
//
// It used to settle whole blocks at once, guess a removal from something
// being absent, know pages by their number, and remember per pair of devices
// what both had last. Each of those kept losing changes or bringing deleted
// things back, so don't go back to them:
//
// - A version made knowing the other one wins, whatever the clocks say.
//   Dates only decide when both sides changed something.
// - A removal is a record of its own. What's merely absent says nothing.
// - Pages have ids of their own, so what's on a page follows it.
// - The outcome is the same whichever two devices sync first.
//
// After changing anything here, run the random sync test with a few hundred
// seeds: SYNC_RUNS=300 fvm flutter test test/features/sync/random

import 'dart:math';

import 'package:flutter/foundation.dart' show listEquals, mergeSort;

import '../../../core/models/score_section.dart';
import '../../../core/values/value_match.dart' show sameValue;
import '../model/canonical.dart';
import '../model/item_record.dart';
import '../model/snapshot.dart';
import '../model/sync_event.dart';
import '../model/sync_options.dart';
import '../model/sync_plan.dart';
import 'ink_merge.dart';
import 'items/group_items.dart';
import 'items/page_layout.dart';
import 'items/score_compose.dart';
import 'items/score_items.dart';
import 'records.dart';
import 'sent_with_ink.dart';
import 'snapshot_ops.dart';

export 'sent_with_ink.dart';

part 'plan_books.dart';
part 'plan_groups.dart';
part 'plan_match.dart';
part 'plan_scores.dart';
part 'plan_sides.dart';

/// A thing taken apart: the values of its items, and their records.
typedef Held = ({Items items, Records records});

/// Works out what a sync changes on each side ([SyncPlan]) from the two
/// sides' [Snapshot]s. Pure: nothing is read or written here.
///
/// Scores are matched by uid, then by identical PDF. Everything either side
/// has is taken apart into items, each settled on its own by its records
/// ([pick]); what comes out is fitted to each side (its libraries and
/// categories, the pages its scores have, what's left out) and put together
/// again. A side gets a change where that isn't what it has.
class Planner {
  Planner(
    this.here,
    this.there,
    this.options, {
    this.hereName = '',
    this.thereName = '',
    this.thereIsFolder = false,
    this.leftOut = const {},
    DateTime? now,
  }) : now = now ?? DateTime.now();

  final Snapshot here;
  final Snapshot there;
  final SyncOptions options;

  /// What the layer with a side's version of some markings is named after.
  final String hereName;
  final String thereName;

  /// [there] is a cloud folder, not a device: it keeps a track's settings
  /// without the file.
  final bool thereIsFolder;

  /// What the user left out.
  final Set<LeftOut> leftOut;
  final DateTime now;

  final SyncPlan plan = SyncPlan();

  /// Scores the sides had under different uids until now.
  final Set<String> _paired = {};

  /// What had something in it renamed, by key ([scoreKey], [groupKey]): its
  /// records are kept anew, and what's in [_rewritten] is written too.
  final Map<SyncSide, Set<String>> _rerecorded = {
    for (final s in SyncSide.values) s: {},
  };
  final Map<SyncSide, Set<String>> _rewritten = {
    for (final s in SyncSide.values) s: {},
  };

  /// The libraries each side has after this sync.
  final Map<SyncSide, Map<String, Held>> _libraries = {
    for (final s in SyncSide.values) s: {},
  };

  /// The scores each side has after this sync, but for those in its Trash.
  late final Map<SyncSide, Set<String>> _live = {
    for (final s in SyncSide.values) s: {..._snap(s).scores.keys},
  };

  /// See [_categoriesOn].
  final Map<SyncSide, ({Map<String, Set<String>> values, Set<String> single})>
  _categories = {};

  Snapshot _snap(SyncSide s) => s == SyncSide.here ? here : there;

  /// Each side's scores, also those in its Trash, by uid: once they're
  /// matched.
  late final Map<SyncSide, Map<String, SideScore>> _known = {
    for (final s in SyncSide.values)
      s: {..._snap(s).trashed, ..._snap(s).scores},
  };

  /// The side the other is made to match; null when neither is.
  late final SyncSide? _source = !options.mirrors
      ? null
      : options.direction == SyncDirection.toOther
      ? SyncSide.here
      : SyncSide.there;

  /// Whether a sync may change [side].
  bool writable(SyncSide side) => switch (options.direction) {
    SyncDirection.twoWay => true,
    SyncDirection.toOther => side == SyncSide.there,
    SyncDirection.toThis => side == SyncSide.here,
  };

  bool _left(SyncSide side, Lane lane, String uid) =>
      leftOut.contains((side: side, lane: lane, uid: uid));

  SyncPlan run() {
    dateSnapshot(here);
    dateSnapshot(there);
    _match();
    _matchCategories();
    for (final uid in {...here.libraries.keys, ...there.libraries.keys}) {
      _group(GroupKind.library, uid);
    }
    _scores();
    for (final uid in {...here.setlists.keys, ...there.setlists.keys}) {
      _group(GroupKind.setlist, uid);
    }
    for (final uid in {...here.papers.keys, ...there.papers.keys}) {
      _group(GroupKind.paper, uid);
    }
    _filesAndStamps();
    return plan;
  }

  void _log(
    SyncEventKind kind, {
    String name = '',
    String uid = '',
    SyncSide? side,
    Lane? lane,
  }) => plan.log.add(
    SyncEvent(kind, name: name, uid: uid, side: side, lane: lane),
  );

  /// What becomes of a thing only [side] has, last changed at [alive]; the
  /// other side deleted it at [goneAt] (null: never had it). [give]: the
  /// other side gets it. [delete]: it goes, as of then.
  ({bool give, DateTime? delete}) _fate(
    SyncSide side,
    int alive,
    DateTime? goneAt,
  ) {
    if (_source case final source?) {
      if (source == side) return (give: true, delete: null);
      final at = max(millisOf(now), alive + 1);
      return (
        give: false,
        delete: options.delete
            ? goneAt != null && millisOf(goneAt) > alive
                  ? goneAt
                  : dateOf(at)
            : null,
      );
    }
    final dead = goneAt != null && millisOf(goneAt) > alive;
    if (dead) {
      return (
        give: false,
        delete: options.delete && writable(side) ? goneAt : null,
      );
    }
    return (give: writable(side.other), delete: null);
  }

  /// [records] of a thing given to a side that deleted it at [goneAt].
  Records _cameBack(Records records, DateTime? goneAt) => goneAt == null
      ? records
      : {
          ...records,
          existsItem: ItemRecord(
            fp: '1',
            at: max(latestOf(records), millisOf(goneAt) + 1),
          ),
        };

  /// Settles each item of what [a] (here) and [b] (there) hold. [lane]:
  /// where a change shows. [paired]: they were two scores until now, and what
  /// their import wrote gives way to what a user did.
  Held _merge(
    Held a,
    Held b, {
    required String uid,
    required Lane Function(String name) lane,
    bool paired = false,
  }) {
    final items = <String, Object?>{};
    final records = <String, ItemRecord>{};
    final (oldA, oldB) = (_earliest(a.records), _earliest(b.records));
    final names = {...a.records.keys, ...b.records.keys};
    for (final name in names) {
      if (isOrder(name)) continue;
      final (ra, rb) = (a.records[name], b.records[name]);
      if (_source case final source? when _unknown(source, name)) {
        final (own, from) = source == SyncSide.here ? (b, a) : (a, b);
        if (own.items.containsKey(name) && !from.items.containsKey(name)) {
          items[name] = own.items[name];
          records[name] = own.records[name]!;
          continue;
        }
      }
      final (record: record, first: first, clash: clash) = _choose(
        ra,
        rb,
        lowA: paired ? oldA + _importTakes : null,
        lowB: paired ? oldB + _importTakes : null,
      );
      if (clash && _source == null && !paired) {
        plan.byClock.add((lane: lane(name), uid: uid));
      }
      records[name] = record;
      if (record.gone) continue;
      final (own, other) = first
          ? (a.items[name], b.items[name])
          : (b.items[name], a.items[name]);
      // The same one, where its file is.
      final same = ra?.fp == rb?.fp;
      items[name] = same && lacksFile(own) && other != null ? other : own;
    }
    items.remove(existsItem);
    for (final name in names) {
      if (!isOrder(name)) continue;
      final (ra, rb) = (a.records[name], b.records[name]);
      final chosen = _choose(ra, rb);
      final (first, other) = chosen.first ? (ra, rb) : (rb, ra);
      final there = arrangedBy(name, items);
      final order = arranged(
        renamedSlot(first?.order ?? const [], other?.order ?? const [], there),
        other?.order ?? const [],
        there,
      );
      if (order.isEmpty) continue;
      items[name] = order;
      records[name] = chosen.record.copyWith(order: order);
    }
    return (items: items, records: records);
  }

  /// Whether item [name] of a score is about a library or category that
  /// [side] doesn't have: that it isn't there says nothing.
  bool _unknown(SyncSide side, String name) {
    if (name.startsWith(libraryItem)) {
      return !_libraries[side]!.containsKey(name.substring(libraryItem.length));
    }
    if (!name.startsWith(valueItem)) return false;
    final category = name.substring(valueItem.length).split('/').first;
    return !_categoriesOn(side).values.containsKey(category);
  }

  /// How long after a score was made its import may still have written parts
  /// of it by itself (crops, bookmarks, key).
  static const _importTakes = 5000;

  static int _earliest(Records records) =>
      records.values.fold(1 << 52, (m, r) => min(m, r.at));

  /// [pick], for a sync that makes one side match the other too, and where
  /// one side knows nothing of the item. What changed up to [lowA] and
  /// [lowB] loses to what changed later.
  Picked _choose(ItemRecord? a, ItemRecord? b, {int? lowA, int? lowB}) {
    if (_source case final source?) {
      final (own, from) = source == SyncSide.here ? (b, a) : (a, b);
      final first = source == SyncSide.here;
      if (from == null) {
        // What the source never had goes.
        return (
          record: own!.gone ? own : own.replacedBy('', 0),
          first: !first,
          clash: false,
        );
      }
      return (
        record: own == null
            ? from
            : own.fp == from.fp
            ? pick(a!, b!).record.copyWith(order: from.order)
            : own.replacedBy(from.fp, from.at, order: from.order),
        first: first,
        clash: false,
      );
    }
    if (a == null) return (record: b!, first: false, clash: false);
    if (b == null) return (record: a, first: true, clash: false);
    if (lowA != null && lowB != null && a.fp != b.fp) {
      final (oldA, oldB) = (a.at <= lowA, b.at <= lowB);
      if (oldA != oldB) {
        final (won, lost) = oldA ? (b, a) : (a, b);
        return (
          record: won.at > lost.at ? won : won.copyWith(at: lost.at + 1),
          first: oldB,
          clash: true,
        );
      }
    }
    return pick(a, b);
  }

  /// The files, custom stamps and shared layers each side needs for what
  /// it gets.
  void _filesAndStamps() {
    for (final side in SyncSide.values) {
      final p = plan.of(side);
      final has = _snap(side).files;
      final source = _snap(side.other);
      final layers = <String>{};
      for (final o in p.ops) {
        final files = switch (o) {
          PutGroup(kind: GroupKind.paper, :final group) => [group.pdf],
          PutScore(:final score) => [score.pdf, score.audio],
          _ => const <FileRef?>[],
        };
        for (final f in files.nonNulls) {
          if (!has.containsKey(f.hash)) p.files[f.hash] = f;
        }
        if (o is! PutScore) continue;
        final ink = o.score.sections[ScoreSection.annotations]?.data;
        for (final id in stampIdsIn(ink)) {
          if (source.stamps[id] case final s?) p.stamps[id] = s;
        }
        layers.addAll(sharedLayerIdsIn(ink));
      }
      p.layers.addAll({
        for (final e in source.layers.entries)
          if (layers.contains(e.key)) e.key: e.value,
      });
    }
  }
}
