import 'dart:async';
import 'dart:io';

import 'package:material_ui/material_ui.dart';

import '../../../core/app_work.dart';
import '../../../core/device_id.dart';
import '../../../core/device_name.dart';
import '../../../core/keep_awake.dart';
import '../local/applier.dart';
import '../local/local_side.dart';
import '../model/sync_event.dart';
import '../model/sync_memory.dart';
import '../model/sync_plan.dart';
import '../run/peer_memory.dart';
import '../run/peer_records.dart';
import '../run/staging.dart';
import '../run/sync_learning.dart';
import '../run/sync_peer.dart' show SyncCancelled, SyncConflict;
import 'connection.dart';
import 'discovery.dart';
import 'protocol.dart';
import 'tcp_link.dart';

/// What a joining device is doing.
enum JoinPhase { idle, connecting, pairing, syncing, done, failed }

/// Joining another device's sync: find hosts nearby (or connect by IP),
/// show the pairing code, then follow along while the host does the work,
/// giving it this library and its files and making the changes it sends.
class DeviceJoiner extends ChangeNotifier {
  DeviceJoiner({LocalSide? local, this.keepScreenOn})
    : local = local ?? LocalSide();

  final LocalSide local;

  /// Whether the screen is to stay on during a sync (null: yes).
  final bool Function()? keepScreenOn;

  JoinPhase phase = JoinPhase.idle;

  /// Hosts found nearby.
  List<NearbyHost> hosts = const [];

  /// The host connected to, and the code both screens show.
  String hostName = '';
  String hostDevice = '';
  String get _peerId => 'device-$hostDevice';
  String code = '';

  /// What the host is asking its owner about (null: nothing).
  String? asking;
  double progress = 0;
  final List<SyncEvent> log = [];
  Object? failure;

  /// How many changes were made here.
  int changed = 0;

  StreamSubscription<List<NearbyHost>>? _search;
  DeviceConnection? _conn;

  /// Goes up with each try to connect, and when one is given up.
  int _attempt = 0;
  bool _disposed = false;

  bool get busy =>
      phase == JoinPhase.connecting ||
      phase == JoinPhase.pairing ||
      phase == JoinPhase.syncing;

  /// Starts looking for hosts nearby.
  void search() {
    if (_search != null) return;
    _search = HostDiscovery.find().listen((h) {
      hosts = h;
      notifyListeners();
    }, onError: (Object _) {});
  }

  Future<void> stopSearching() async {
    await _search?.cancel();
    _search = null;
  }

  /// Connects to [h].
  Future<void> connectTo(NearbyHost h) async {
    if (!h.compatible) {
      _failed(const DeviceError(DeviceProblem.version));
      return;
    }
    await connectAddress(h.address, h.port);
  }

  /// Connects to a host by its address.
  Future<void> connectAddress(String address, int port) =>
      connect(() => TcpLink.connect(address, port));

  /// Joins over the link [open] makes. One that's there only after this was
  /// cancelled or closed is let go of again.
  Future<void> connect(Future<ByteLink> Function() open) async {
    _start();
    final attempt = ++_attempt;
    try {
      final link = await open();
      if (attempt != _attempt) return await link.close();
      await join(link);
    } on Object catch (e) {
      if (attempt == _attempt) _failed(e);
    }
  }

  void _start() {
    phase = JoinPhase.connecting;
    failure = null;
    log.clear();
    progress = 0;
    changed = 0;
    asking = null;
    notifyListeners();
  }

  /// Joins over [link] (Wi-Fi or Bluetooth).
  Future<void> join(ByteLink link) async {
    if (phase != JoinPhase.connecting) _start();
    final conn = DeviceConnection(link);
    _conn = conn;
    conn
      ..onRequest = _serve
      ..onFile = (hash) async => local.file(hash);
    conn.messages.listen(_message);
    unawaited(
      conn.done.catchError((Object e) {
        // Not when it was ended here.
        if (busy && identical(_conn, conn)) _failed(e);
      }),
    );
    final r = await conn.request({
      't': 'hello',
      'v': DeviceProtocol.version,
      'name': DeviceName.current,
      'device': DeviceId.current,
      'clock': DateTime.now().millisecondsSinceEpoch,
    }, timeout: const Duration(seconds: 15));
    switch (r['t']) {
      case 'pair':
        hostName = r['name'] as String? ?? '';
        hostDevice = r['device'] as String? ?? '';
        code = r['code'] as String? ?? '';
        phase = JoinPhase.pairing;
        notifyListeners();
      case 'busy':
        throw const DeviceError(DeviceProblem.busy);
      case 'version':
        throw const DeviceError(DeviceProblem.version);
      default:
        throw const DeviceError(DeviceProblem.refused);
    }
  }

  void _message(Map<String, Object?> m) {
    switch (m['t']) {
      case 'accepted':
        phase = JoinPhase.syncing;
      case 'refused':
        _failed(const DeviceError(DeviceProblem.refused));
        return;
      case 'event':
        final kind = SyncEventKind.values.asNameMap()[m['k']];
        if (kind == null) return;
        final side = SyncSide.values.asNameMap()[m['s']];
        log.add(
          SyncEvent(
            kind,
            name: m['n'] as String? ?? '',
            pieces: m['pieces'] as String? ?? '',
            // The host's "here" is the other side here.
            side: side?.other,
            lane: Lane.values.asNameMap()[m['l']],
            index: m['i'] as int? ?? 0,
            count: m['c'] as int? ?? 0,
          ),
        );
      case 'progress':
        progress = (m['p'] as num? ?? 0).toDouble();
      case 'asking':
        asking = m['title'] as String?;
      case 'done':
        final ok = m['ok'] == true;
        phase = ok ? JoinPhase.done : JoinPhase.failed;
        if (ok) {
          progress = 1;
          PeerRecords.synced(_peerId, name: hostName, scores: 0, twoWay: false);
        } else {
          // An older host doesn't say why.
          failure = switch (m['why']) {
            'cancelled' => const SyncCancelled(),
            'conflict' => const SyncConflict(),
            _ => const DeviceError(DeviceProblem.ended),
          };
        }
        unawaited(_close());
    }
    notifyListeners();
  }

  Future<Map<String, Object?>?> _serve(Map<String, Object?> m) async {
    switch (m['t']) {
      case 'snapshot':
        final snap = await local.snapshot();
        return {
          't': 'snapshot',
          's': snap.toJson(),
          'mark': ?PeerMemory.of(_peerId)?.mark,
        };
      case 'apply':
        final plan = SidePlan.fromJson(
          ((m['plan'] as Map?) ?? const {}).cast(),
        );
        // Edited here since the host read it: it reads it again.
        await local.check(plan);
        // The host may never hear that they were made.
        if (PeerMemory.of(_peerId)?.memory case final known?) {
          final now = await local.saved(only: plan.touched);
          await PeerMemory.sending(
            _peerId,
            mark: null,
            before: known,
            memory: withoutSent(known, plan, now),
          );
        }
        changed = await _apply(plan);
        notifyListeners();
        final now = await local.saved(only: plan.touched);
        return {
          't': 'applied',
          'changes': changed,
          'has': fingerprintsOf(now).toJson(),
        };
      case 'remember':
        // A restore put another library here meanwhile.
        if (!local.isCurrent) throw const SyncCancelled();
        await PeerMemory.save(
          _peerId,
          mark: m['mark']! as String,
          memory: SyncMemory.fromJson((m['memory']! as Map).cast()),
        );
        return {'t': 'remembered'};
    }
    return {'t': 'error', 'message': 'Unknown request'};
  }

  Future<int> _apply(SidePlan plan) async {
    final conn = _conn!;
    final staging = Staging(_peerId);
    final staged = <String, File>{};
    for (final ref in plan.files.values) {
      if (local.file(ref.hash) != null) continue;
      staged[ref.hash] =
          await staging.ready(ref) ??
          await staging.receive(ref, (dest) => conn.fetchFile(ref.hash, dest));
    }
    final n = await LocalApplier(
      files: (h) => staged[h] ?? local.file(h),
      fingerprints: local.fingerprints,
      onEvent: (e) {
        log.add(e);
        notifyListeners();
      },
    ).apply(plan, check: local.check);
    await staging.clear();
    return n;
  }

  void _failed(Object e) {
    failure = e;
    phase = JoinPhase.failed;
    notifyListeners();
    unawaited(_close());
  }

  /// Stops the sync from this side.
  Future<void> cancel() async {
    _attempt++;
    _conn?.send({'t': 'cancel'});
    await _close();
    phase = JoinPhase.idle;
    notifyListeners();
  }

  Future<void> _close() async {
    final c = _conn;
    _conn = null;
    await c?.close();
  }

  /// Back to choosing a host.
  void reset() {
    phase = JoinPhase.idle;
    failure = null;
    notifyListeners();
  }

  /// Ends the sync's hold on the app ([_hold]); null when it has none.
  Completer<void>? _held;

  /// While syncing, the screen stays on (a device that sleeps loses its
  /// link), and the background isn't leaving the app.
  void _hold() {
    final on = phase == JoinPhase.syncing && !_disposed;
    if (on == (_held != null)) return;
    if (on) {
      final held = _held = Completer<void>();
      unawaited(AppWork.during(() => held.future));
      if (keepScreenOn?.call() ?? true) KeepAwake.set(this, on: true);
    } else {
      _held?.complete();
      _held = null;
      KeepAwake.set(this, on: false);
    }
  }

  /// A sync still finishing here after the screen closed tells nobody.
  @override
  void notifyListeners() {
    _hold();
    if (!_disposed) super.notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _hold();
    _attempt++;
    unawaited(stopSearching());
    unawaited(_close());
    super.dispose();
  }
}
