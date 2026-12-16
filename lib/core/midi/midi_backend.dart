import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_midi_command/flutter_midi_command.dart';
import 'package:flutter_midi_command_ble/flutter_midi_command_ble.dart';
import 'package:universal_ble/universal_ble.dart';

/// A MIDI device as the app shows it.
typedef MidiDeviceInfo = ({
  String id,
  String name,
  bool connected,
  bool bluetooth,
});

/// One message received from [device] (its id: two alike share a name).
typedef MidiInput = ({List<int> bytes, String device});

/// What [MidiHub] needs from the platform: devices, connecting, sending
/// and receiving. [PluginMidiBackend] is the real one; tests use a fake.
abstract class MidiBackend {
  Future<List<MidiDeviceInfo>> devices();
  Future<void> connect(String id);
  void disconnect(String id);

  /// Whether this platform can find Bluetooth MIDI devices at all.
  bool get bluetoothSupported;

  /// Starts a Bluetooth MIDI scan; false when Bluetooth is off or not
  /// allowed.
  Future<bool> startBluetoothScan();
  void stopBluetoothScan();

  void send(List<int> bytes, String deviceId);

  Stream<MidiInput> get input;

  /// Fires when devices appear, disappear or change state.
  Stream<void> get changes;
}

/// [MidiBackend] on `flutter_midi_command`: USB and system MIDI devices
/// everywhere it runs, Bluetooth MIDI through `universal_ble` (Android,
/// iOS, macOS; Windows has USB only).
class PluginMidiBackend implements MidiBackend {
  PluginMidiBackend()
    : _midi = MidiCommand(
        bleTransport: _bluetooth ? UniversalBleMidiTransport() : null,
      );

  final MidiCommand _midi;
  final Map<String, MidiDevice> _byId = {};

  @override
  bool get bluetoothSupported => _bluetooth;

  static bool get _bluetooth =>
      !kIsWeb &&
      {
        TargetPlatform.android,
        TargetPlatform.iOS,
        TargetPlatform.macOS,
      }.contains(defaultTargetPlatform);

  @override
  Future<List<MidiDeviceInfo>> devices() async {
    final list = await _midi.devices ?? const <MidiDevice>[];
    _byId
      ..clear()
      ..addEntries(list.map((d) => MapEntry(d.id, d)));
    return [
      for (final d in list)
        (
          id: d.id,
          name: d.name,
          connected: d.connected,
          bluetooth: d.type == MidiDeviceType.ble,
        ),
    ];
  }

  @override
  Future<void> connect(String id) async {
    final d = _byId[id];
    if (d != null && !d.connected) await _midi.connectToDevice(d);
  }

  @override
  void disconnect(String id) {
    if (_byId[id] case final d?) _midi.disconnectDevice(d);
  }

  @override
  Future<bool> startBluetoothScan() async {
    if (!_bluetooth) return false;
    try {
      // Android 12+ asks for "Nearby devices" here.
      await UniversalBle.requestPermissions();
    } on Object {
      return false;
    }
    await _midi.startBluetooth();
    await _midi.waitUntilBluetoothIsInitialized().timeout(
      const Duration(seconds: 12),
    );
    if (_midi.bluetoothState != BluetoothState.poweredOn) return false;
    await _midi.startScanningForBluetoothDevices();
    return true;
  }

  @override
  void stopBluetoothScan() {
    if (_bluetooth) _midi.stopScanningForBluetoothDevices();
  }

  @override
  void send(List<int> bytes, String deviceId) =>
      _midi.sendData(Uint8List.fromList(bytes), deviceId: deviceId);

  @override
  Stream<MidiInput> get input =>
      (_midi.onMidiPacketReceived ?? const Stream<MidiPacket>.empty()).map(
        (p) => (bytes: p.data.toList(), device: p.device.id),
      );

  @override
  Stream<void> get changes =>
      _midi.onMidiSetupChanged ?? const Stream<void>.empty();
}
