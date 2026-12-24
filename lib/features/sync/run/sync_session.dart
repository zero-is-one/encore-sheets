import 'dart:async';
import 'dart:io';

import 'package:material_ui/material_ui.dart';

import '../../../core/app_work.dart';
import '../../../core/device_name.dart';
import '../../../core/keep_awake.dart';
import '../../../core/storage/app_storage.dart';
import '../engine/answers.dart';
import '../engine/merge_asker.dart';
import '../engine/plan_filter.dart';
import '../engine/planner.dart';
import '../engine/remember.dart';
import '../local/applier.dart';
import '../local/local_side.dart';
import '../model/snapshot.dart';
import '../model/sync_event.dart';
import '../model/sync_memory.dart';
import '../model/sync_options.dart';
import '../model/sync_plan.dart';
import 'peer_memory.dart';
import 'peer_records.dart';
import 'staging.dart';
import 'sync_learning.dart';
import 'sync_peer.dart';
import 'sync_warnings.dart';

export 'sync_warnings.dart' show SyncWarning, SyncWarningKind;

/// Asks the user: merge questions, and warnings to confirm.
abstract class SyncPrompter implements MergeAsker {
  Future<bool> confirm(SyncWarning w);
}

/// Where a sync is.
enum SyncPhase { idle, reading, ready, running, done, failed, cancelled }

/// What a finished sync did: the changes on each side, and how many scores
/// both sides had marked, with the other version now on a hidden layer.
typedef SyncReport = ({int here, int there, int kept});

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

  /// The sync making changes now, if any.
  static SyncSession? current;

  SyncPhase phase = SyncPhase.idle;
  double progress = 0;
  final List<SyncEvent> log = [];

  /// What would change, without asking anything ([prepare]).
  SyncPlan? preview;

  /// The preview with nothing left out (to put changes back).
  SyncPlan? full;
  Snapshot? _here;
  Snapshot? _there;

  /// What both sides had after their last sync; null when nothing is
  /// remembered, or either side doesn't come from it any more.
  SyncMemory? _memory;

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

  /// Changes made on the other side by this run, also by a try that didn't
  /// get further ([SyncConflict]).
  int _sent = 0;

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
    // Trying again after a cancelled sync.
    _cancel = false;
    notifyListeners();
    try {
      await _read();
      await replan();
      await _rememberSame();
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
    final plan = await _planner(here, there, asker).run();
    plan.unanswered = asker.pending.length + asker.unmatched;
    pending = asker.pending;
    full = plan;
    preview = withoutLeftOut(plan, leftOut);
    notifyListeners();
  }

  Planner _planner(Snapshot here, Snapshot there, MergeAsker asker) => Planner(
    here.copy(),
    there.copy(),
    options,
    asker: asker,
    memory: _memory,
    hereName: DeviceName.current,
    thereName: peer.name,
    thereIsFolder: peer.isFolder,
  );

  /// Remembers that both sides have the same when there's nothing to sync:
  /// no run follows to do it.
  Future<void> _rememberSame() async {
    final plan = full;
    if (plan == null ||
        plan.changes > 0 ||
        plan.unanswered > 0 ||
        options.direction != SyncDirection.twoWay) {
      return;
    }
    await _remember(plan, _here!, _there!);
  }

  /// Remembers what both sides have now that [plan]'s changes were made.
  /// Failing that the sync is still done: the next one goes by what was
  /// remembered before.
  Future<void> _remember(SyncPlan plan, Snapshot here, Snapshot there) async {
    try {
      await rememberSync(
        peer: peer,
        local: local,
        options: options,
        plan: plan,
        here: here,
        there: there,
        before: _memory,
      );
    } on Object catch (e) {
      debugPrint('Could not remember the sync: $e');
    }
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
  bool get _stale => AppStorage.edits != local.readAt || peer.rereadForRun;

  /// Whether a run may do something even with no changes in the [preview]:
  /// import files dropped into the folder, or put right what it says of
  /// its files.
  bool get mayFindMore =>
      peer.rereadForRun ||
      (peer.outdated &&
          !peer.readOnly &&
          options.direction != SyncDirection.toThis);

  /// Both sides were read, and a sync has nothing to do.
  bool get upToDate {
    final plan = preview;
    return phase == SyncPhase.ready &&
        plan != null &&
        plan.changes + plan.unanswered == 0 &&
        !mayFindMore;
  }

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
    final known = PeerMemory.of(peer.id);
    final sent = known?.sent;
    _memory = known == null || !peer.follows(known.mark)
        ? null
        : sent != null && peer.follows(sent.mark)
        ? sent.memory
        : known.memory;
    _check();
  }

  /// Makes the changes, asking [prompter] about differences and warnings.
  Future<SyncReport?> run(SyncPrompter prompter) =>
      AppWork.during(() => _run(prompter));

  Future<SyncReport?> _run(SyncPrompter prompter) async {
    phase = SyncPhase.running;
    _cancel = false;
    _sent = 0;
    failure = null;
    notifyListeners();
    if (options.keepScreenOn) KeepAwake.set(this, on: true);
    peer.running = true;
    current = this;
    running.value = true;
    try {
      for (var attempt = 0; ; attempt++) {
        // The preview's reading is reused unless something changed since
        // (or a retry after another device wrote the folder, or this one
        // was edited).
        if (attempt > 0 || _here == null || _there == null || _stale) {
          await _read();
        }
        try {
          report = await _once(prompter);
          break;
        } on SyncConflict catch (e) {
          if (attempt >= 2) rethrow;
          if (!e.edited) _event(SyncEvent(SyncEventKind.retrying));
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
      if (identical(current, this)) current = null;
      running.value = false;
      KeepAwake.set(this, on: false);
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
      await _planner(here, there, AnsweringAsker(answers, prompter)).run(),
      leftOut,
    );
    _check();
    plan.log
        .where(
          (e) => e.kind != SyncEventKind.comparing || !options.onlyDifferences,
        )
        .forEach(log.add);
    notifyListeners();
    for (final w in warningsFor(
      plan,
      peer: peer,
      options: options,
      here: here,
      there: there,
    )) {
      if (!await prompter.confirm(w)) throw const SyncCancelled();
    }
    final staging = Staging(peer.id);
    final staged = await _receive(plan.here, staging);
    _check();
    File? source(String hash) => staged[hash] ?? local.file(hash);
    if (!peer.readOnly &&
        (!plan.there.isEmpty ||
            // The next device goes by what the folder says.
            peer.outdated && options.direction != SyncDirection.toThis)) {
      _event(SyncEvent(SyncEventKind.applying, side: SyncSide.there));
      final known = _memory;
      peer.sending = known == null || plan.there.isEmpty
          ? null
          : (mark) => PeerMemory.sending(
              peer.id,
              mark: mark,
              before: known,
              memory: withoutSent(
                withoutCleared(known, plan),
                plan.there,
                there,
              ),
            );
      await peer.apply(
        plan.there,
        local.file,
        // Sending may take long: it stops between two files.
        (e) {
          _check();
          _event(e);
        },
        (d, t) {
          _check();
          _progress(0.6 + 0.3 * d / (t == 0 ? 1 : t));
        },
      );
      _sent += plan.there.changes;
    }
    _check();
    _event(SyncEvent(SyncEventKind.applying, side: SyncSide.here));
    final changedHere = await LocalApplier(
      files: source,
      fingerprints: local.fingerprints,
      onEvent: _event,
    ).apply(plan.here, check: local.check);
    await staging.clear();
    final kept = plan.keptInk.length;
    if (kept > 0) _event(SyncEvent(SyncEventKind.keptInk, count: kept));
    await _remember(plan, here, there);
    PeerRecords.synced(
      peer.id,
      name: peer.name,
      scores: there.scores.length,
      twoWay: options.direction == SyncDirection.twoWay,
    );
    _here = null;
    _there = null;
    return (here: changedHere, there: _sent, kept: kept);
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
}
