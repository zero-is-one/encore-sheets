import 'dart:async';

import 'package:encore_sheets/core/midi/midi_backend.dart';

/// A [MidiBackend] with devices set by the test; records what's sent.
class FakeMidiBackend implements MidiBackend {
  FakeMidiBackend([List<MidiDeviceInfo>? devices])
    : list =
          devices ??
          [
            (id: 'u1', name: 'FP-30X', connected: false, bluetooth: false),
            (id: 'b1', name: 'BlueBoard', connected: false, bluetooth: true),
          ];

  List<MidiDeviceInfo> list;
  final sent = <(List<int>, String)>[];
  bool bluetoothOn = true;
  bool scanning = false;

  @override
  bool bluetoothSupported = true;
  // Never closed: each test makes a new fake.
  // ignore: close_sinks
  final _input = StreamController<MidiInput>.broadcast(sync: true);
  // ignore: close_sinks
  final _changes = StreamController<void>.broadcast();

  void _set(String id, {required bool connected}) => list = [
    for (final d in list)
      d.id == id
          ? (
              id: d.id,
              name: d.name,
              connected: connected,
              bluetooth: d.bluetooth,
            )
          : d,
  ];

  /// A message from a device, as the platform would deliver it.
  void press(List<int> bytes, {String from = 'u1'}) =>
      _input.add((bytes: bytes, device: from));

  /// The devices here now, as the platform would tell of a change.
  void nowHere(List<MidiDeviceInfo> devices) {
    list = devices;
    _changes.add(null);
  }

  /// Connections asked for, by device id.
  final asked = <String>[];

  /// Connecting fails (and, as platforms do, tells of a change).
  bool refuses = false;

  @override
  Future<List<MidiDeviceInfo>> devices() async => list;

  @override
  Future<void> connect(String id) async {
    asked.add(id);
    _changes.add(null);
    if (refuses) throw StateError('refused');
    _set(id, connected: true);
  }

  @override
  void disconnect(String id) => _set(id, connected: false);

  @override
  Future<bool> startBluetoothScan() async => scanning = bluetoothOn;

  @override
  void stopBluetoothScan() => scanning = false;

  @override
  void send(List<int> bytes, String deviceId) => sent.add((bytes, deviceId));

  @override
  Stream<MidiInput> get input => _input.stream;

  @override
  Stream<void> get changes => _changes.stream;
}
