import 'dart:async';
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../../../core/storage/app_storage.dart';
import '../engine/answers.dart';
import '../engine/merge_asker.dart';
import '../engine/plan_filter.dart';
import '../engine/planner.dart';
import '../local/applier.dart';
import '../local/local_side.dart';
import '../model/snapshot.dart';
import '../model/sync_event.dart';
import '../model/sync_options.dart';
import '../model/sync_plan.dart';
import 'peer_records.dart';
import 'staging.dart';
import 'sync_peer.dart';

/// Something the user confirms before a sync goes on.
enum SyncWarningKind {
  /// The side being updated has scores; the source has none.
  emptySource,

  /// Many scores would go to the Trash on one side.
  massDelete,

  /// The two clocks disagree: "newest wins" may pick wrongly.
  clockSkew,

  /// The cloud folder has no library yet: upload this one?
  newFolder,
}

class SyncWarning {
  const SyncWarning(this.kind, {this.side, this.count = 0, this.offset});

  final SyncWarningKind kind;
  final SyncSide? side;
  final int count;
  final Duration? offset;
}

/// Asks the user: merge questions, and warnings to confirm.
abstract class SyncPrompter implements MergeAsker {
  Future<bool> confirm(SyncWarning w);
}

/// Where a sync is.
enum SyncPhase { idle, reading, ready, running, done, failed, cancelled }

/// What a finished sync did.
typedef SyncReport = ({int here, int there});

/// One sync with one peer: read both sides and preview what would change
/// ([prepare]), then make the changes ([run]), with progress and a status
/// log for the screen.
class SyncSession extends ChangeNotifier {
  SyncSession(this.peer, this.options, {LocalSide? local})
    : local = local ?? LocalSide();

  final SyncPeer peer;
  SyncOptions options;
  final LocalSide local;

  /// Whether any sync is making changes now (the screen asks before
  /// closing).
  static final running = ValueNotifier<bool>(false);

  SyncPhase phase = SyncPhase.idle;
  double progress = 0;
  final List<SyncEvent> log = [];

  /// What would change, without asking anything ([prepare]).
  SyncPlan? preview;

  /// The preview with nothing left out (to put changes back).
  SyncPlan? full;
  Snapshot? _here;
  Snapshot? _there;

  /// [AppStorage.revision] when this device was read: a later change
  /// here means reading it again before syncing.
  int _readAt = -1;

  /// "Ask me" answers given before syncing (per difference or per lane).
  final MergeAnswers answers = MergeAnswers();

  /// Changes the user left out.
  final Set<LeftOut> leftOut = {};

  /// Differences no answer covers yet (from the preview).
  List<MergeQuestion> pending = const [];

  /// Why the sync failed ([SyncPhase.failed]).
  Object? failure;
  SyncReport? report;

  bool _cancel = false;

  /// How many scores each side has (after [prepare]).
  int get hereScores => _here?.scores.length ?? 0;
  int get thereScores => _there?.scores.length ?? 0;
  int get hereSetlists => _here?.setlists.length ?? 0;
  int get thereSetlists => _there?.setlists.length ?? 0;

  void _event(SyncEvent e) {
    log.add(e);
    notifyListeners();
  }

  void _progress(double p) {
    // Held below 100% until really done.
    progress = p.clamp(0, 0.99);
    notifyListeners();
  }

  void _check() {
    if (_cancel) throw const SyncCancelled();
  }

  /// Reads both sides and works out a preview.
  Future<void> prepare() async {
    phase = SyncPhase.reading;
    failure = null;
    notifyListeners();
    try {
      await _read();
      await replan();
      phase = SyncPhase.ready;
    } on Object catch (e) {
      failure = e;
      phase = e is SyncCancelled ? SyncPhase.cancelled : SyncPhase.failed;
      _event(SyncEvent(SyncEventKind.failed, name: '$e'));
    }
    notifyListeners();
  }

  /// Works the preview out again (after the options changed).
  Future<void> replan() async {
    final here = _here, there = _there;
    if (here == null || there == null) return;
    final asker = PreviewAsker(answers);
    final plan = await Planner(
      here.copy(),
      there.copy(),
      options,
      asker: asker,
    ).run();
    plan.unanswered = asker.pending.length + asker.unmatched;
    pending = asker.pending;
    full = plan;
    preview = withoutLeftOut(plan, leftOut);
    notifyListeners();
  }

  /// Leaves the changes in [items] out of the sync, or puts them back.
  Future<void> setLeftOut(Iterable<LeftOut> items, {required bool out}) {
    if (out) {
      leftOut.addAll(items);
    } else {
      leftOut.removeAll(items);
    }
    return replan();
  }

  /// Answers [q] before syncing ([pick] null: skip it).
  Future<void> answer(MergeQuestion q, SyncSide? pick) {
    answers.byKey[q.key] = pick;
    return replan();
  }

  /// Answers every question in [lane] the same way.
  Future<void> answerLane(Lane lane, SyncSide? pick) {
    answers.byKey.removeWhere(
      (key, _) => pending.any((q) => q.key == key && q.lane == lane),
    );
    answers.byLane[lane] = pick;
    return replan();
  }

  /// Whether this device changed since it was read, or the other side
  /// must be read again to run (it imports files when it really syncs).
  bool get _stale => AppStorage.revision != _readAt || peer.rereadForRun;

  /// Reads the other side, then this one (reading the other side may add
  /// scores here: files dropped into a cloud folder).
  Future<void> _read() async {
    _event(SyncEvent(SyncEventKind.started, name: peer.name));
    _event(SyncEvent(SyncEventKind.reading, side: SyncSide.there));
    _there = await peer.snapshot(
      _event,
      (d, t) => _progress(0.1 * d / (t == 0 ? 1 : t)),
    );
    _check();
    _event(SyncEvent(SyncEventKind.reading, side: SyncSide.here));
    _here = await local.snapshot(
      onScore: (d, t) => _progress(0.1 + 0.1 * d / (t == 0 ? 1 : t)),
    );
    _readAt = AppStorage.revision;
    _check();
  }

  /// Makes the changes, asking [prompter] about differences and warnings.
  Future<SyncReport?> run(SyncPrompter prompter) async {
    phase = SyncPhase.running;
    _cancel = false;
    failure = null;
    notifyListeners();
    if (options.keepScreenOn) {
      unawaited(WakelockPlus.enable().catchError((Object _) {}));
    }
    peer.running = true;
    running.value = true;
    try {
      for (var attempt = 0; ; attempt++) {
        // The preview's reading is reused unless something changed since
        // (or a retry after another device wrote the folder).
        if (attempt > 0 || _here == null || _there == null || _stale) {
          await _read();
        }
        try {
          report = await _once(prompter);
          break;
        } on SyncConflict {
          if (attempt >= 2) rethrow;
          _event(SyncEvent(SyncEventKind.retrying));
        }
      }
      phase = SyncPhase.done;
      progress = 1;
      _event(SyncEvent(SyncEventKind.finished));
    } on SyncCancelled {
      phase = SyncPhase.cancelled;
      _event(SyncEvent(SyncEventKind.cancelled));
    } on Object catch (e) {
      failure = e;
      phase = SyncPhase.failed;
      _event(SyncEvent(SyncEventKind.failed, name: '$e'));
    } finally {
      peer.running = false;
      running.value = false;
      if (options.keepScreenOn) {
        unawaited(WakelockPlus.disable().catchError((_) {}));
      }
      await peer.close();
      notifyListeners();
    }
    return report;
  }

  /// Stops at the next step. Changes already made stay.
  void cancel() {
    _cancel = true;
  }

  Future<SyncReport> _once(SyncPrompter prompter) async {
    final here = _here!, there = _there!;
    final plan = withoutLeftOut(
      await Planner(
        here.copy(),
        there.copy(),
        options,
        asker: AnsweringAsker(answers, prompter),
      ).run(),
      leftOut,
    );
    _check();
    plan.log
        .where(
          (e) => e.kind != SyncEventKind.comparing || !options.onlyDifferences,
        )
        .forEach(log.add);
    notifyListeners();
    if (!await _warnings(plan, prompter, here, there)) {
      throw const SyncCancelled();
    }
    final staging = Staging(peer.id);
    final staged = await _receive(plan.here, staging);
    _check();
    File? source(String hash) => staged[hash] ?? local.file(hash);
    if (!peer.readOnly && !plan.there.isEmpty) {
      _event(SyncEvent(SyncEventKind.applying, side: SyncSide.there));
      await peer.apply(
        plan.there,
        local.file,
        _event,
        (d, t) => _progress(0.6 + 0.3 * d / (t == 0 ? 1 : t)),
      );
    }
    _check();
    _event(SyncEvent(SyncEventKind.applying, side: SyncSide.here));
    final changedHere = await LocalApplier(
      files: source,
      fingerprints: local.fingerprints,
      onEvent: _event,
    ).apply(plan.here);
    await staging.clear();
    PeerRecords.synced(
      peer.id,
      name: peer.name,
      scores: there.scores.length,
      twoWay: options.direction == SyncDirection.twoWay,
    );
    _here = null;
    _there = null;
    return (here: changedHere, there: peer.readOnly ? 0 : plan.there.changes);
  }

  /// Receives the files this side needs, reusing ones already staged.
  Future<Map<String, File>> _receive(SidePlan plan, Staging staging) async {
    final out = <String, File>{};
    final need = [
      for (final f in plan.files.values)
        if (local.file(f.hash) == null) f,
    ];
    for (final (i, ref) in need.indexed) {
      _check();
      final ready = await staging.ready(ref);
      if (ready != null) {
        out[ref.hash] = ready;
        continue;
      }
      _event(
        SyncEvent(
          SyncEventKind.receiving,
          index: i + 1,
          count: need.length,
          name: ref.ext,
        ),
      );
      out[ref.hash] = await staging.receive(
        ref,
        (dest) => peer.fetch(ref, dest),
      );
      _progress(0.2 + 0.4 * (i + 1) / need.length);
    }
    return out;
  }

  Future<bool> _warnings(
    SyncPlan plan,
    SyncPrompter prompter,
    Snapshot here,
    Snapshot there,
  ) async {
    if (peer.isNew &&
        !await prompter.confirm(const SyncWarning(SyncWarningKind.newFolder))) {
      return false;
    }
    final offset = peer.clockOffset;
    if (offset != null &&
        offset.abs() > const Duration(minutes: 2) &&
        options.rule == MergeRule.newest &&
        !await prompter.confirm(
          SyncWarning(SyncWarningKind.clockSkew, offset: offset),
        )) {
      return false;
    }
    for (final (side, target, source) in [
      (SyncSide.here, here, there),
      (SyncSide.there, there, peer.readOnly ? null : here),
    ]) {
      if (source == null) continue;
      if (options.direction != SyncDirection.twoWay &&
          !target.isEmpty &&
          source.isEmpty &&
          !plan.of(side).isEmpty &&
          !await prompter.confirm(
            SyncWarning(SyncWarningKind.emptySource, side: side),
          )) {
        return false;
      }
      final trashed = plan.of(side).ops.whereType<TrashScore>().length;
      if (trashed > 10 &&
          trashed > target.scores.length / 4 &&
          !await prompter.confirm(
            SyncWarning(SyncWarningKind.massDelete, side: side, count: trashed),
          )) {
        return false;
      }
    }
    return true;
  }
}
