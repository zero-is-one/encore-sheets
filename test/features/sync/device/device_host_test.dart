import 'dart:async';

import 'package:encore_sheets/features/sync/device/connection.dart';
import 'package:encore_sheets/features/sync/device/device_host.dart';
import 'package:encore_sheets/features/sync/device/protocol.dart';
import 'package:flutter_test/flutter_test.dart';

import 'connection_test.dart' show pipe;

void main() {
  test('two devices joining at once: the second hears it is busy', () async {
    final host = DeviceHost()..phase = HostPhase.waiting;
    // Both connect before either says hello.
    final joiners = <DeviceConnection>[];
    for (var i = 0; i < 2; i++) {
      final (a, b) = pipe();
      unawaited(host.accept(a));
      joiners.add(DeviceConnection(b));
    }
    Future<Object?> hello(int i) async => (await joiners[i].request({
      't': 'hello',
      'v': DeviceProtocol.version,
      'name': 'Device $i',
      'device': 'd$i',
    }))['t'];
    expect(await hello(0), 'pair');
    expect(await hello(1), 'busy');
    expect(host.phase, HostPhase.request);
    expect(host.request!.name, 'Device 0');

    // The second one leaves: the first is still being asked about.
    await joiners[1].close();
    await Future<void>.delayed(const Duration(milliseconds: 100));
    expect(host.phase, HostPhase.request);
    expect(host.request!.name, 'Device 0');

    // The first one leaves: another can join.
    await joiners[0].close();
    await Future<void>.delayed(const Duration(milliseconds: 100));
    expect(host.phase, HostPhase.waiting);
    expect(host.request, isNull);
    await host.stop();
  });
}
