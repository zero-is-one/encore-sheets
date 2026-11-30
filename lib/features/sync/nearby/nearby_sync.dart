import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../../../core/library/library.dart';
import '../../../core/net/lan_beacon.dart';
import '../../share/score_package.dart';
import '../library_merge.dart';
import '../sync_run.dart';
import '../sync_settings.dart';
import 'json_channel.dart';

/// Syncing straight with another device on the same network, paired by a
/// 6-digit code: one device shows the code ([host]), the other types it
/// ([join]). The joining device takes the host's newer items, then the
/// host takes the joiner's, with the same per-item merge as a folder.
///
/// Wire: the host answers UDP broadcasts for its code on
/// [discoveryPort] with its TCP port; the joiner connects and they swap
/// JSON lines (`hello`/`welcome`, then `manifest` and `pdf` requests one
/// way, `swap`, the same the other way, `done`).
class NearbySync extends ChangeNotifier {
  NearbySync._();

  static final shared = NearbySync._();

  static const discoveryPort = 47322;
  static const _prefix = 'ENCORESYNC';

  /// How long a shown code stays valid.
  static const hostFor = Duration(minutes: 10);

  /// The code shown while hosting (null: not hosting).
  String? code;

  /// What happened last ("Synced with Studio iPad · …").
  String status = '';

  /// Busy syncing with the other device.
  bool syncing = false;

  /// The code typed on this device, for Sync now.
  String typedCode = '';

  /// Called after the library changed through a sync this device hosted.
  ValueChanged<SyncReport>? onHostedSync;

  ServerSocket? _server;
  LanBeacon? _beacon;
  Timer? _expiry;

  bool get hosting => code != null;

  static String get _deviceName {
    try {
      return Platform.localHostname;
    } on Object {
      return 'Device';
    }
  }

  void _set({String? status, bool? syncing}) {
    if (status != null) this.status = status;
    if (syncing != null) this.syncing = syncing;
    notifyListeners();
  }

  /// Shows a new code and waits for the other device.
  Future<void> host() async {
    await stop();
    final r = Random.secure();
    final c = [for (var i = 0; i < 6; i++) r.nextInt(10)].join();
    final server = await ServerSocket.bind(InternetAddress.anyIPv4, 0);
    server.listen(_accept);
    _server = server;
    _beacon = await LanBeacon.answer(
      port: discoveryPort,
      prefix: _prefix,
      code: c,
      payload: '${server.port}',
    );
    _expiry = Timer(hostFor, stop);
    code = c;
    _set(status: 'Type this code on the other device');
  }

  /// Stops showing the code.
  Future<void> stop() async {
    _expiry?.cancel();
    _expiry = null;
    _beacon?.close();
    _beacon = null;
    await _server?.close();
    _server = null;
    if (code == null) return;
    code = null;
    _set(status: '');
  }

  Future<void> _accept(Socket socket) async {
    final ch = JsonChannel(socket);
    if (syncing) {
      ch.send({'t': 'busy'});
      return ch.close();
    }
    try {
      final hello = await ch.next(timeout: const Duration(seconds: 10));
      if (hello['t'] != 'hello' || hello['code'] != code) {
        ch.send({'t': 'denied'});
        return;
      }
      final name = hello['name'] as String? ?? 'the other device';
      ch.send({'t': 'welcome', 'name': _deviceName});
      _set(status: 'Syncing with $name…', syncing: true);
      await serveLibrary(ch, until: 'swap');
      final report = await runSync(ChannelPeer(ch));
      ch.send({'t': 'done'});
      SyncSettings.shared.update(
        () => SyncSettings.shared.lastSync = DateTime.now(),
      );
      _set(status: 'Synced with $name · ${report.summary}');
      onHostedSync?.call(report);
    } on Object catch (e) {
      _set(status: 'Sync failed: ${_plain(e)}');
    } finally {
      _set(syncing: false);
      await ch.close();
    }
  }

  /// Syncs with the device showing [joinCode] on this network.
  Future<SyncReport> join(String joinCode) async {
    final c = joinCode.replaceAll(RegExp(r'\D'), '');
    if (c.length != 6) {
      throw const FormatException(
        'Type the 6-digit code from the other device',
      );
    }
    _set(status: 'Looking for the other device…', syncing: true);
    try {
      final found = await LanBeacon.find(
        port: discoveryPort,
        prefix: _prefix,
        code: c,
      );
      final port = int.tryParse(found?.$2 ?? '');
      if (found == null || port == null) {
        throw const SocketException(
          'No device on this network is showing that code',
        );
      }
      // Closed with the channel below.
      // ignore: close_sinks
      final socket = await Socket.connect(
        found.$1,
        port,
        timeout: const Duration(seconds: 5),
      );
      final ch = JsonChannel(socket);
      try {
        ch.send({'t': 'hello', 'code': c, 'name': _deviceName});
        final w = await ch.next(timeout: const Duration(seconds: 10));
        if (w['t'] != 'welcome') {
          throw SocketException(
            w['t'] == 'busy'
                ? 'The other device is busy syncing'
                : 'The other device refused the code',
          );
        }
        final name = w['name'] as String? ?? 'the other device';
        _set(status: 'Syncing with $name…');
        final report = await runSync(ChannelPeer(ch));
        ch.send({'t': 'swap'});
        await serveLibrary(ch, until: 'done');
        SyncSettings.shared.update(
          () => SyncSettings.shared.lastSync = DateTime.now(),
        );
        _set(status: 'Synced with $name');
        return report;
      } finally {
        await ch.close();
      }
    } on Object catch (e) {
      _set(status: 'Sync failed: ${_plain(e)}');
      rethrow;
    } finally {
      _set(syncing: false);
    }
  }

  static String _plain(Object e) => '$e'
      .replaceFirst(RegExp(r'^\w*Exception: '), '')
      .replaceFirst(RegExp(r', errno = .*$'), '');
}

/// Answers the other device's `manifest` and `pdf` requests from this
/// library until it sends [until].
Future<void> serveLibrary(JsonChannel ch, {required String until}) async {
  final (state, manifest) = await prepareLocal();
  while (true) {
    final m = await ch.next(timeout: const Duration(minutes: 5));
    final t = m['t'];
    if (t == until) return;
    if (t == 'manifest') {
      ch.send({'t': 'manifest', 'm': manifest.toJson()});
    } else if (t == 'pdf') {
      final s = Library.shared.scoreByUid(m['uid'] as String? ?? '');
      if (s == null) {
        ch.send({'t': 'error', 'message': 'No such score'});
        continue;
      }
      ch.send({'t': 'pdf', 'b64': base64.encode(await scorePdfBytes(s))});
    } else {
      throw FormatException('Unexpected message "$t"');
    }
  }
}

/// The other device, over [ch], as a read-only [SyncPeer].
class ChannelPeer extends SyncPeer {
  ChannelPeer(this.ch);

  final JsonChannel ch;

  @override
  bool get writable => false;

  @override
  Future<SyncManifest?> readManifest() async {
    ch.send({'t': 'manifest'});
    final m = await ch.next();
    if (m['t'] != 'manifest') {
      throw const FormatException('Expected a manifest');
    }
    return SyncManifest.fromJson(((m['m'] as Map?) ?? const {}).cast());
  }

  @override
  Future<Uint8List> readPdf(String uid) async {
    ch.send({'t': 'pdf', 'uid': uid});
    final m = await ch.next(timeout: const Duration(minutes: 5));
    if (m['t'] != 'pdf') {
      throw SocketException('The other device has no PDF for a score ($uid)');
    }
    return base64.decode(m['b64'] as String? ?? '');
  }

  @override
  Future<void> writePdf(String uid, Uint8List bytes) async {}

  @override
  Future<void> writeManifest(SyncManifest m) async {}
}
