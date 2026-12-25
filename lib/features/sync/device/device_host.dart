import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../../../core/device_id.dart';
import '../../../core/device_name.dart';
import '../model/sync_options.dart';
import '../run/sync_peer.dart' show SyncConflict;
import '../run/sync_session.dart';
import 'connection.dart';
import 'discovery.dart';
import 'protocol.dart';
import 'remote_peer.dart';
import 'tcp_link.dart';

/// What a host is doing.
enum HostPhase { idle, waiting, request, connected }

/// A device asking to sync, and the code both screens show.
typedef JoinRequest = ({String name, String device, String code});

/// Hosting a device sync: listening on Wi-Fi (and Bluetooth, given a
/// link), announced nearby. A device that connects shows a code on both
/// screens; once [accept]ed, [session] runs the sync from here, and the
/// joining device's screen follows along.
class DeviceHost extends ChangeNotifier {
  HostPhase phase = HostPhase.idle;

  /// The device asking to connect ([HostPhase.request]).
  JoinRequest? request;

  /// The sync with the connected device ([HostPhase.connected]).
  SyncSession? session;

  /// This device's addresses and port, for Connect by IP.
  List<String> addresses = const [];
  int port = DeviceProtocol.port;

  /// Why hosting failed, if it did.
  Object? failure;

  ServerSocket? _server;
  Future<void> Function()? _stopAnnouncing;
  DeviceConnection? _conn;
  Completer<bool>? _decision;
  Duration? _offset;
  int _sent = 0;

  /// The options the sync uses (the host's).
  SyncOptions Function() options = () => SyncRules.defaults(SyncMode.device);

  /// How this device is announced nearby.
  @visibleForTesting
  var announce = HostDiscovery.announce;

  /// Goes up with each [start] and [stop]: a start that isn't the last one
  /// any more undoes what it still did.
  int _run = 0;
  bool _disposed = false;

  /// Starts listening and announcing.
  Future<void> start() async {
    final stopped = stop();
    final run = _run;
    await stopped;
    if (run != _run) return;
    failure = null;
    try {
      ServerSocket server;
      try {
        server = await ServerSocket.bind(
          InternetAddress.anyIPv4,
          DeviceProtocol.port,
        );
      } on SocketException {
        server = await ServerSocket.bind(InternetAddress.anyIPv4, 0);
      }
      if (run != _run) {
        await server.close();
        return;
      }
      _server = server;
      port = server.port;
      server.listen((s) => unawaited(accept(TcpLink(s))));
      final found = await _localAddresses();
      if (run != _run) return;
      addresses = found;
      phase = HostPhase.waiting;
      notifyListeners();
      try {
        final end = await announce(
          name: DeviceName.current,
          device: DeviceId.current,
          port: port,
        );
        if (run != _run) return await end();
        _stopAnnouncing = end;
      } on Object {
        // Connect by IP still works without announcing.
      }
    } on Object catch (e) {
      if (run != _run) return;
      failure = e;
      phase = HostPhase.idle;
      notifyListeners();
    }
  }

  static Future<List<String>> _localAddresses() async {
    try {
      final all = await NetworkInterface.list(type: InternetAddressType.IPv4);
      return [
        for (final i in all)
          for (final a in i.addresses)
            if (!a.isLoopback) a.address,
      ];
    } on Object {
      return const [];
    }
  }

  /// Takes a device connecting over [link].
  Future<void> accept(ByteLink link) async {
    if (phase != HostPhase.waiting) {
      final busy = DeviceConnection(link);
      busy.onRequest = (_) async => {'t': 'busy'};
      _closeSoon(busy);
      return;
    }
    final conn = DeviceConnection(link);
    final hello = Completer<Map<String, Object?>>();
    conn.onRequest = (m) async {
      if (m['t'] != 'hello' || hello.isCompleted) {
        return {'t': 'error', 'message': 'Unexpected'};
      }
      if (m['v'] != DeviceProtocol.version) {
        hello.completeError(const DeviceError(DeviceProblem.version));
        return {'t': 'version'};
      }
      // Another device said hello first, or hosting stopped meanwhile.
      if (phase != HostPhase.waiting) {
        hello.completeError(const DeviceError(DeviceProblem.busy));
        return {'t': 'busy'};
      }
      hello.complete(m);
      _conn = conn;
      phase = HostPhase.request;
      _decision = Completer<bool>();
      final code = [for (var i = 0; i < 4; i++) Random.secure().nextInt(10)]
          .join();
      request = (
        name: m['name'] as String? ?? '',
        device: m['device'] as String? ?? '',
        code: code,
      );
      final clock = m['clock'] as int?;
      _offset = clock == null
          ? null
          : Duration(
              milliseconds: clock - DateTime.now().millisecondsSinceEpoch,
            );
      return {
        't': 'pair',
        'code': code,
        'name': DeviceName.current,
        'device': DeviceId.current,
      };
    };
    try {
      await hello.future.timeout(const Duration(seconds: 15));
    } on DeviceError {
      // Once it has the answer.
      _closeSoon(conn);
      return;
    } on Object {
      await conn.close();
      return;
    }
    notifyListeners();
    unawaited(conn.done.catchError((Object _) => _lost(conn)));
    if (!await _decision!.future) {
      conn.send({'t': 'refused'});
      await conn.close();
      if (_conn != conn) return;
      _conn = null;
      request = null;
      phase = HostPhase.waiting;
      notifyListeners();
      return;
    }
    conn.send({'t': 'accepted'});
    conn.messages.listen((m) {
      if (m['t'] == 'cancel') session?.cancel();
    });
    final r = request!;
    final s = SyncSession(
      RemoteDevicePeer(
        conn,
        name: r.name,
        device: r.device,
        clockOffset: _offset,
      ),
      options(),
    );
    _sent = 0;
    _doneSent = false;
    _wasSettled = false;
    s.addListener(_forward);
    session = s;
    phase = HostPhase.connected;
    notifyListeners();
  }

  /// The owner tapped Accept ([ok]) or Refuse.
  void decide({required bool ok}) {
    final d = _decision;
    if (d != null && !d.isCompleted) d.complete(ok);
  }

  /// Tells the joining device a question is on screen here ([title]),
  /// or no longer (null).
  void asking(String? title) => _conn?.send({'t': 'asking', 'title': ?title});

  /// Whether the connected device's sync is over, or has nothing to do:
  /// leaving stops nothing.
  bool get settled => switch (session) {
    null => false,
    final s =>
      s.upToDate ||
          s.phase == SyncPhase.done ||
          s.phase == SyncPhase.failed ||
          s.phase == SyncPhase.cancelled,
  };
  bool _wasSettled = false;

  /// Sends the session's new log lines and progress to the joining device.
  void _forward() {
    final s = session;
    final conn = _conn;
    if (settled != _wasSettled) {
      _wasSettled = settled;
      notifyListeners();
    }
    if (s == null || conn == null || !conn.isOpen) return;
    for (final e in s.log.skip(_sent)) {
      conn.send({
        't': 'event',
        'k': e.kind.name,
        'n': e.name,
        if (e.side case final side?) 's': side.name,
        if (e.lane case final lane?) 'l': lane.name,
        'i': e.index,
        'c': e.count,
      });
    }
    _sent = s.log.length;
    conn.send({'t': 'progress', 'p': s.progress});
    final over = switch (s.phase) {
      SyncPhase.done || SyncPhase.failed || SyncPhase.cancelled => true,
      _ => false,
    };
    if (over && !_doneSent) {
      _doneSent = true;
      conn.send({
        't': 'done',
        'ok': s.phase == SyncPhase.done,
        'why': ?switch (s) {
          SyncSession(phase: SyncPhase.cancelled) => 'cancelled',
          SyncSession(phase: SyncPhase.failed, failure: SyncConflict()) =>
            'conflict',
          _ => null,
        },
      });
    }
  }

  bool _doneSent = false;

  static void _closeSoon(DeviceConnection conn) =>
      unawaited(Future<void>.delayed(const Duration(seconds: 5), conn.close));

  void _lost(DeviceConnection conn) {
    if (phase == HostPhase.request && _conn == conn) {
      _conn = null;
      request = null;
      phase = HostPhase.waiting;
      notifyListeners();
    }
  }

  /// Ends the connection with the joined device and goes back to waiting.
  /// With nothing to sync, that device hears that it's done.
  Future<void> finish() async {
    session?.removeListener(_forward);
    if ((session?.upToDate ?? false) && !_doneSent && _conn!.isOpen) {
      _doneSent = true;
      _conn!.send({'t': 'done', 'ok': true});
    }
    await _conn?.close();
    _conn = null;
    session = null;
    request = null;
    phase = _server == null ? HostPhase.idle : HostPhase.waiting;
    notifyListeners();
  }

  /// Stops hosting.
  Future<void> stop() async {
    _run++;
    decide(ok: false);
    await finish();
    await _stopAnnouncing?.call().catchError((Object _) {});
    _stopAnnouncing = null;
    await _server?.close();
    _server = null;
    phase = HostPhase.idle;
    notifyListeners();
  }

  /// Stopping goes on for a moment after [dispose].
  @override
  void notifyListeners() {
    if (!_disposed) super.notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    unawaited(stop());
    super.dispose();
  }
}
