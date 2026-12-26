import 'dart:async';
import 'dart:io';

import 'package:material_ui/material_ui.dart';

import '../../../core/app_work.dart';
import '../../../core/device_name.dart';
import '../../../core/keep_awake.dart';
import '../../../core/library/library.dart';
import '../../../core/storage/app_storage.dart';
import '../backup/backup_peer.dart';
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
import 'sync_warnings.dart';

export 'sync_warnings.dart' show SyncWarning, SyncWarningKind;

/// Asks the user to confirm warnings.
abstract interface class SyncPrompter {
  Future<bool> confirm(SyncWarning w);
}

/// Where a sync is.
enum SyncPhase { idle, reading, ready, running, done, failed, cancelled }

/// What a finished sync did: the changes on each side, and how many scores
/// both sides had marked, with the other version now on a hidden layer.
typedef SyncReport = ({int here, int there, int kept});

/// How much a side has.
typedef _Size = ({int scores, int setlists});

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

  /// What would change ([prepare]).
  SyncPlan? preview;

  /// The preview with nothing left out (to put changes back).
  SyncPlan? full;
  Snapshot? _here;
  Snapshot? _there;

  /// Changes the user left out.
  final Set<LeftOut> leftOut = {};

  /// Why the sync failed ([SyncPhase.failed]).
  Object? failure;
  SyncReport? report;

  bool _cancel = false;

  /// Changes made on the other side by this run, also by a try that didn't
  /// get further ([SyncConflict]).
  int _sent = 0;

  /// What each side had left once the changes were made.
  _Size _hereAfter = (scores: 0, setlists: 0);
  _Size _thereAfter = (scores: 0, setlists: 0);

  /// How many scores each side has (after [prepare]).
  int get hereScores => _here?.scores.length ?? _hereAfter.scores;
  int get thereScores => _there?.scores.length ?? _thereAfter.scores;
  int get hereSetlists => _here?.setlists.length ?? _hereAfter.setlists;
  int get thereSetlists => _there?.setlists.length ?? _thereAfter.setlists;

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

  /// [prepare] was called again while it read.
  bool _again = false;

  /// Reads both sides and works out a preview.
  Future<void> prepare() async {
    if (phase == SyncPhase.reading) {
      _again = true;
      return;
    }
    phase = SyncPhase.reading;
    failure = null;
    // Trying again after a cancelled sync.
    _cancel = false;
    notifyListeners();
    try {
      do {
        _again = false;
        await _read();
        await replan();
        await _landSame();
      } while (_again);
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
    full = _plan(here, there);
    preview = leftOut.isEmpty ? full : _plan(here, there, leftOut);
    notifyListeners();
  }

  SyncPlan _plan(
    Snapshot here,
    Snapshot there, [
    Set<LeftOut> leftOut = const {},
  ]) => Planner(
    here.copy(),
    there.copy(),
    options,
    hereName: DeviceName.current,
    thereName: peer.name,
    thereIsFolder: peer.isFolder,
    leftOut: leftOut,
  ).run();

  /// Keeps what this device learns when there's nothing to sync: no run
  /// follows to do it. When something was deleted changes what its Trash
  /// brings back, so that waits for one ([mayFindMore]).
  Future<void> _landSame() async {
    final plan = full!;
    if (plan.here.isEmpty && plan.there.isEmpty && plan.here.deleted.isEmpty) {
      await local.land(plan.here);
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

  /// Whether this device changed since it was read, or the other side
  /// must be read again to run (it imports files when it really syncs).
  bool get _stale => AppStorage.edits != local.readAt || peer.rereadForRun;

  /// Whether a run may do something even with no changes in the [preview]:
  /// import files dropped into the folder, put right what it says of its
  /// files, or tell when something was deleted.
  bool get mayFindMore =>
      peer.rereadForRun ||
      _tells(preview) ||
      (preview?.here.deleted.isNotEmpty ?? false);

  /// Whether the other side is written to though it has no changes in [plan].
  bool _tells(SyncPlan? plan) =>
      !peer.readOnly &&
      ((plan?.there.deleted.isNotEmpty ?? false) ||
          // The next device goes by what the folder says.
          peer.outdated && options.direction != SyncDirection.toThis);

  /// Both sides were read, and a sync has nothing to do.
  bool get upToDate {
    final plan = preview;
    return phase == SyncPhase.ready &&
        plan != null &&
        plan.changes == 0 &&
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
    _check();
  }

  /// Makes the changes, asking [prompter] about warnings.
  Future<SyncReport?> run(SyncPrompter prompter) =>
      AppWork.during(() => _run(prompter));

  Future<SyncReport?> _run(SyncPrompter prompter) async {
    phase = SyncPhase.running;
    _cancel = false;
    _sent = 0;
    failure = null;
    notifyListeners();
    KeepAwake.set(this, on: true);
    peer.library = Library.shared;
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
      peer.library = null;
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
    final plan = _plan(here, there, leftOut);
    _check();
    log.addAll(plan.log);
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
    if (!peer.readOnly && !plan.there.isEmpty || _tells(plan)) {
      _event(SyncEvent(SyncEventKind.applying, side: SyncSide.there));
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
      snapshot: switch (peer) {
        BackupPeer(:final file) => file,
        _ => null,
      },
    ).apply(plan.here, check: local.check);
    await staging.clear();
    final kept = plan.keptInk.length;
    if (kept > 0) _event(SyncEvent(SyncEventKind.keptInk, count: kept));
    await local.land(plan.here);
    PeerRecords.synced(
      peer.id,
      name: peer.name,
      scores: there.scores.length,
      twoWay: options.direction == SyncDirection.twoWay,
    );
    final lib = Library.shared;
    _hereAfter = (scores: lib.scores.length, setlists: lib.setlists.length);
    _thereAfter = _after(there, plan.there);
    _here = null;
    _there = null;
    return (here: changedHere, there: _sent, kept: kept);
  }

  /// What [side] has once [plan]'s changes are made there.
  static _Size _after(Snapshot side, SidePlan plan) {
    var (scores, setlists) = (side.scores.length, side.setlists.length);
    for (final op in plan.ops) {
      switch (op) {
        case PutScore(isNew: true):
          scores++;
        case TrashScore():
          scores--;
        case PutGroup(kind: GroupKind.setlist, :final group):
          if (!side.setlists.containsKey(group.uid)) setlists++;
        case DeleteGroup(kind: GroupKind.setlist):
          setlists--;
        default:
          break;
      }
    }
    return (scores: scores, setlists: setlists);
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
