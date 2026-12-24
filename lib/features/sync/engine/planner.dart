import 'package:flutter/foundation.dart' show mergeSort;

import '../../../core/models/score_section.dart';
import '../../../core/values/value_match.dart' show foldValue, sameValue;
import '../../reader/annotation/stamps/carried_images.dart'
    show carriedImagePrefix;
import '../model/canonical.dart';
import '../model/details_view.dart';
import '../model/pieces.dart';
import '../model/snapshot.dart';
import '../model/sync_event.dart';
import '../model/sync_memory.dart';
import '../model/sync_options.dart';
import '../model/sync_plan.dart';
import 'category_uids.dart';
import 'hold_pages.dart';
import 'ink_merge.dart';
import 'keep_categories.dart';
import 'keep_libraries.dart';
import 'merge_asker.dart';
import 'snapshot_ops.dart';

part 'planner_details.dart';
part 'planner_files.dart';
part 'planner_folders.dart';
part 'planner_groups.dart';
part 'planner_libraries.dart';
part 'planner_match.dart';
part 'planner_pages.dart';
part 'planner_parts.dart';
part 'planner_places.dart';
part 'planner_scores.dart';

/// Works out what a sync changes on each side ([SyncPlan]) from the two
/// sides' [Snapshot]s and the [SyncOptions]. Pure: nothing is read or
/// written here.
///
/// Scores are matched by uid, then by identical PDF; each part of a score
/// both sides have is settled on its own (newest, always one side, or
/// asking), and with two-way "newest" annotations are merged page by page
/// ([InkMerge]); a score one side lacks is added there, or deleted where it is,
/// as the direction and the deletion records say. Items bring their parent
/// along, and a parent that items still use is never deleted. Setlists and
/// libraries are settled the same way, and so are the user's blank papers.
///
/// [memory] is what both sides had after their last sync (null: nothing is
/// remembered). "Newest" takes the side that changed since; only when both
/// did, or it isn't known, do the dates decide.
///
/// With [asker] null (a preview), differences that would be asked about
/// are counted in [SyncPlan.unanswered] and left out.
class Planner {
  Planner(
    this.here,
    this.there,
    this.options, {
    this.asker,
    this.memory,
    this.hereName = '',
    this.thereName = '',
    this.thereIsFolder = false,
    DateTime? now,
  }) : now = now ?? DateTime.now();

  final Snapshot here;
  final Snapshot there;
  final SyncOptions options;
  final MergeAsker? asker;
  final SyncMemory? memory;

  /// What the layer with a side's version of some markings is named after.
  final String hereName;
  final String thereName;
  final DateTime now;

  /// [there] is a cloud folder, not a device: see [_ownTracks].
  final bool thereIsFolder;

  /// Scores the sides had under different uids until now: what's remembered
  /// under those isn't about this pair.
  final Set<String> _paired = {};

  /// Scores whose sides show different pages, by uid.
  final Map<String, _Pages> _moved = {};

  /// Pieces deleted because the pages their book gets are without theirs.
  final Set<String> _lostPages = {};

  /// Each side's pieces, by their book's uid.
  late final Map<SyncSide, Map<String, List<SideScore>>> _pieces = {
    for (final side in SyncSide.values)
      side: _snap(side).scores.values.where((s) => s.isItem).fold({}, (m, s) {
        (m[s.parent] ??= []).add(s);
        return m;
      }),
  };

  late final SyncPlan plan = SyncPlan(thereIsFolder: thereIsFolder);

  /// Libraries whose categories took other uids on a side.
  final Map<SyncSide, Set<String>> _renamedIn = {
    for (final s in SyncSide.values) s: {},
  };

  /// Libraries deleted on a side that this sync puts back there.
  final Map<SyncSide, Set<String>> _librariesBack = {
    for (final s in SyncSide.values) s: {},
  };

  /// Categories deleted on a side that this sync puts back there.
  final Map<SyncSide, Set<Object?>> _categoriesBack = {
    for (final s in SyncSide.values) s: {},
  };

  /// The values scores have in each category once this sync is done
  /// ([foldValue]).
  final Map<Object?, Set<String>> _valuesUsed = {};

  /// An answer given for every remaining difference.
  SyncSide? _forAll;
  bool _answeredAll = false;

  Snapshot _snap(SyncSide s) => s == SyncSide.here ? here : there;

  /// Whether a sync may change [side].
  bool writable(SyncSide side) => switch (options.direction) {
    SyncDirection.twoWay => true,
    SyncDirection.toOther => side == SyncSide.there,
    SyncDirection.toThis => side == SyncSide.here,
  };

  Future<SyncPlan> run() async {
    for (final side in SyncSide.values) {
      plan.of(side).audio = options.audio != AudioMode.ignore;
    }
    await _match();
    _matchCategories();
    await _librariesFirst();
    await _scores();
    keepCategoryUids(plan);
    _parents();
    if (options.groups) {
      if (_piecewise) _findValuesUsed();
      await _groups(GroupKind.library);
      await _groups(GroupKind.setlist);
      await _groups(GroupKind.paper);
      _dropGoneLibraries();
    }
    _noteShelves();
    keepLibraries(plan);
    keepCategoryValues(plan);
    keepValuesUsed(plan);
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

  /// What [memory] has of part [name] of score [uid].
  String? _was(String uid, String name) =>
      _paired.contains(uid) ? null : memory?.part(uid, name);

  /// What [memory] has of a page (or the layers) of score [uid]'s ink.
  String? Function(String key) _inkWas(String uid) =>
      (key) => _paired.contains(uid) ? null : memory?.inkWas(uid, key);

  /// The one side that isn't as it [was] after the last sync; null when
  /// both changed or that isn't known.
  static SyncSide? _onlyChanged(String? was, String here, String there) {
    if (was == null || (here == was) == (there == was)) return null;
    return here == was ? SyncSide.there : SyncSide.here;
  }

  /// Changes to different pieces ([Pieces]) of something both sides have
  /// are all kept.
  bool get _piecewise =>
      options.rule == MergeRule.newest &&
      options.direction == SyncDirection.twoWay;

  /// The one side whose [names] of the pieces [a] (here) and [b] (there)
  /// changed since the last sync, when that's known.
  static SyncSide? _onlyChangedIn(
    Iterable<String> names,
    PieceWas was,
    Pieces a,
    Pieces b,
  ) {
    if (names.any((n) => was(n) == null)) return null;
    final here = names.any((n) => was(n) != (a[n] ?? ''));
    final there = names.any((n) => was(n) != (b[n] ?? ''));
    return here == there ? null : (here ? SyncSide.here : SyncSide.there);
  }

  /// Which side piece [name] comes from: the one that changed it, or (with
  /// nothing remembered) the only one that has it. Null when neither says.
  static SyncSide? _pieceFrom(String name, PieceWas was, Pieces a, Pieces b) {
    if (was(name) != null) return _onlyChangedIn([name], was, a, b);
    final (x, y) = (a[name] ?? '', b[name] ?? '');
    if (x.isEmpty == y.isEmpty) return null;
    return x.isEmpty ? SyncSide.there : SyncSide.here;
  }

  /// Which side wins a difference ([q]), by the merge rule; null to leave
  /// both as they are. [changed] is the one side that changed since the last
  /// sync, when that's known.
  Future<SyncSide?> _decide(MergeQuestion q, {SyncSide? changed}) async {
    switch (options.rule) {
      case MergeRule.alwaysThis:
        return SyncSide.here;
      case MergeRule.alwaysOther:
        return SyncSide.there;
      case MergeRule.onlyNew:
        return null;
      case MergeRule.newest:
        if (changed != null) return changed;
        plan.byClock.add((lane: q.lane, uid: q.uid));
        final a = q.hereAt ?? DateTime.utc(1970);
        final b = q.thereAt ?? DateTime.utc(1970);
        if (a.isAfter(b)) return SyncSide.here;
        if (b.isAfter(a)) return SyncSide.there;
        return _tieBreak(q);
      case MergeRule.ask:
      case MergeRule.onlyNewAsk:
        if (_answeredAll) return _forAll;
        final asker = this.asker;
        if (asker == null) {
          plan.unanswered++;
          return null;
        }
        final a = await asker.ask(q);
        if (a.forAll) {
          _answeredAll = true;
          _forAll = a.pick;
        }
        return a.pick;
    }
  }

  /// Equal times: the larger content wins, so both sides pick alike.
  SyncSide _tieBreak(MergeQuestion q) {
    String key(Object? v) => switch (v) {
      final SectionValue s => s.key,
      final SideGroup g => g.key,
      _ => '',
    };
    return key(q.here).compareTo(key(q.there)) >= 0
        ? SyncSide.here
        : SyncSide.there;
  }
}
