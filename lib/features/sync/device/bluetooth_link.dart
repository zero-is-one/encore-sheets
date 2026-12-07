import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'connection.dart';
import 'protocol.dart';

/// Library sync over Bluetooth (classic RFCOMM), Android to Android. The
/// app's own Android code does the Bluetooth work (BluetoothSync.kt,
/// BluetoothLinks.kt); this side talks to it over platform channels.
abstract final class BluetoothSync {
  static const _methods = MethodChannel('encore/bluetooth');
  static const _accept = EventChannel('encore/bluetooth/accept');
  static const _scan = EventChannel('encore/bluetooth/scan');
  static const _data = EventChannel('encore/bluetooth/data');

  /// Open links by id, hearing what the data channel carries.
  static final _links = <int, BluetoothLink>{};
  static StreamSubscription<Object?>? _dataSub;

  /// Bluetooth sync works here (Android only).
  static bool get supported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  static void _check() {
    if (!supported) {
      throw UnsupportedError('Bluetooth sync works on Android only');
    }
  }

  /// Asks for the permissions (Android 12+: BLUETOOTH_CONNECT,
  /// BLUETOOTH_SCAN, BLUETOOTH_ADVERTISE; older: location) and to turn
  /// Bluetooth on. True when ready.
  static Future<bool> ensureReady() async {
    _check();
    try {
      return await _methods.invokeMethod<bool>('ensureReady') ?? false;
    } on PlatformException {
      return false; // No Bluetooth, or already asking.
    }
  }

  /// Asks the system to make this device discoverable for [seconds].
  static Future<bool> makeVisible({int seconds = 300}) async {
    _check();
    try {
      return await _methods.invokeMethod<bool>('makeVisible', {
            'seconds': seconds,
          }) ??
          false;
    } on PlatformException {
      return false;
    }
  }

  /// Starts an RFCOMM server for [DeviceProtocol.bluetoothUuid]; each
  /// incoming connection arrives as a [ByteLink] (a [BluetoothLink]).
  /// Cancelling the subscription stops the server.
  static Stream<ByteLink> listen() {
    _check();
    _listenData();
    return _accept
        .receiveBroadcastStream(DeviceProtocol.bluetoothUuid)
        .handleError((Object e) {
          throw DeviceError(
            DeviceProblem.failed,
            e is PlatformException ? e.message ?? e.code : '$e',
          );
        }, test: (e) => e is PlatformException)
        .asyncMap((e) {
          final m = (e as Map).cast<String, Object?>();
          return _open(
            m['id']! as int,
            name: m['name'] as String? ?? '',
            address: m['address'] as String? ?? '',
          );
        });
  }

  /// Discovers nearby devices (bonded ones first, then discovery
  /// results), as the list grows. Cancelling stops discovery.
  static Stream<List<NearbyHost>> scan() {
    _check();
    return _scan.receiveBroadcastStream().map(
      (e) => [
        for (final d in (e as List).cast<Map<Object?, Object?>>())
          NearbyHost(
            name: d['name'] as String? ?? d['address']! as String,
            device: d['address']! as String,
            address: d['address']! as String,
            port: 0,
          ),
      ],
    );
  }

  /// Connects to the device with Bluetooth [address]. Throws
  /// [DeviceError] ([DeviceProblem.unreachable]) on failure.
  static Future<ByteLink> connect(String address) async {
    _check();
    _listenData();
    final int? id;
    try {
      id = await _methods.invokeMethod<int>('connect', {
        'address': address,
        'uuid': DeviceProtocol.bluetoothUuid,
      });
    } on Exception catch (e) {
      throw DeviceError(DeviceProblem.unreachable, '$e');
    }
    if (id == null) throw const DeviceError(DeviceProblem.unreachable);
    return _open(id, address: address);
  }

  /// Registers link [id], then has the native side start reading it.
  static Future<BluetoothLink> _open(
    int id, {
    String name = '',
    String address = '',
  }) async {
    final link = BluetoothLink._(id, name: name, address: address);
    _links[id] = link;
    try {
      await _methods.invokeMethod<void>('start', {'id': id});
    } on PlatformException catch (e) {
      link._ended(e.message ?? e.code);
      throw DeviceError(DeviceProblem.lost, e.message ?? e.code);
    }
    return link;
  }

  static void _listenData() {
    _dataSub ??= _data.receiveBroadcastStream().listen(_onData);
  }

  static void _onData(Object? event) {
    final m = (event! as Map).cast<String, Object?>();
    final link = _links[m['id']];
    if (link == null) return;
    if (m['bytes'] case final Uint8List bytes) link._input.add(bytes);
    if (m['done'] == true) link._ended(m['error'] as String?);
  }

  /// Forgets open links and the data channel (tests only).
  @visibleForTesting
  static Future<void> debugReset() async {
    await _dataSub?.cancel();
    _dataSub = null;
    _links.clear();
  }
}

/// A [ByteLink] over a Bluetooth RFCOMM socket, run by the app's Android
/// code. Writes go out in order; [flush] waits for them to be written.
class BluetoothLink implements ByteLink {
  BluetoothLink._(this.id, {this.name = '', this.address = ''});

  final int id;

  /// The other device's Bluetooth name (accepted links), and address.
  final String name;
  final String address;

  final _input = StreamController<List<int>>();
  Future<void> _last = Future.value();
  Object? _error;
  bool _closed = false;

  @override
  Stream<List<int>> get input => _input.stream;

  @override
  void write(List<int> bytes) {
    if (_error case final e?) throw e;
    if (_closed) throw const DeviceError(DeviceProblem.lost, 'closed');
    final data = bytes is Uint8List ? bytes : Uint8List.fromList(bytes);
    _last = BluetoothSync._methods
        .invokeMethod<void>('write', {'id': id, 'bytes': data})
        .then(
          (_) {},
          onError: (Object e) {
            _error ??= DeviceError(
              DeviceProblem.lost,
              e is PlatformException ? e.message ?? e.code : '$e',
            );
          },
        );
  }

  @override
  Future<void> flush() async {
    await _last;
    if (_error case final e?) throw e;
  }

  @override
  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    BluetoothSync._links.remove(id);
    try {
      // Native closes once what was queued has gone out.
      await BluetoothSync._methods.invokeMethod<void>('close', {'id': id});
    } on PlatformException {
      // Already gone.
    }
    // Not awaited: it waits for a listener that may never come.
    if (!_input.isClosed) unawaited(_input.close());
  }

  /// The socket ended (with [error], when it broke).
  void _ended(String? error) {
    _closed = true;
    BluetoothSync._links.remove(id);
    if (_input.isClosed) return;
    if (error != null) _input.addError(DeviceError(DeviceProblem.lost, error));
    unawaited(_input.close());
  }
}
