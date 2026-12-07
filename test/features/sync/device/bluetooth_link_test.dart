import 'dart:async';

import 'package:encore_sheets/features/sync/device/bluetooth_link.dart';
import 'package:encore_sheets/features/sync/device/connection.dart';
import 'package:encore_sheets/features/sync/device/protocol.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

const _methods = MethodChannel('encore/bluetooth');
const _accept = EventChannel('encore/bluetooth/accept');
const _scan = EventChannel('encore/bluetooth/scan');
const _data = EventChannel('encore/bluetooth/data');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  late List<MethodCall> calls;
  late MockStreamHandlerEventSink? dataSink;

  setUp(() {
    calls = [];
    dataSink = null;
    messenger
      ..setMockMethodCallHandler(_methods, (call) async {
        calls.add(call);
        switch (call.method) {
          case 'connect':
            final args = call.arguments as Map;
            if (args['address'] == 'bad') {
              throw PlatformException(code: 'unreachable');
            }
            return 7;
          case 'ensureReady':
            return true;
        }
        return null;
      })
      ..setMockStreamHandler(
        _data,
        MockStreamHandler.inline(
          onListen: (_, sink) => dataSink = sink,
          onCancel: (_) => dataSink = null,
        ),
      );
  });

  tearDown(() async {
    await BluetoothSync.debugReset();
    messenger
      ..setMockMethodCallHandler(_methods, null)
      ..setMockStreamHandler(_data, null)
      ..setMockStreamHandler(_accept, null)
      ..setMockStreamHandler(_scan, null);
  });

  test('connect, write, read, close', () async {
    final link = await BluetoothSync.connect('AA:BB');
    expect(calls.map((c) => c.method), ['connect', 'start']);
    expect(calls[0].arguments, {
      'address': 'AA:BB',
      'uuid': DeviceProtocol.bluetoothUuid,
    });
    expect(calls[1].arguments, {'id': 7});

    link.write([1, 2, 3]);
    await link.flush();
    expect(calls.last.method, 'write');
    expect(calls.last.arguments, {
      'id': 7,
      'bytes': Uint8List.fromList([1, 2, 3]),
    });

    final got = <int>[];
    final done = Completer<void>();
    link.input.listen(got.addAll, onDone: done.complete);
    dataSink!.success({
      'id': 7,
      'bytes': Uint8List.fromList([4, 5]),
    });
    dataSink!.success({
      'id': 99, // Another link: ignored.
      'bytes': Uint8List.fromList([9]),
    });
    await pumpEventQueue();
    expect(got, [4, 5]);

    await link.close();
    expect(calls.last.method, 'close');
    expect(calls.last.arguments, {'id': 7});
    await done.future;
    expect(() => link.write([1]), throwsA(isA<DeviceError>()));
  });

  test('the other side hanging up ends the input with an error', () async {
    final link = await BluetoothSync.connect('AA:BB');
    final errors = <Object>[];
    final done = Completer<void>();
    link.input.listen((_) {}, onError: errors.add, onDone: done.complete);
    dataSink!.success({'id': 7, 'done': true, 'error': 'reset'});
    await done.future;
    expect(errors.single, isA<DeviceError>());
  });

  test('a failed write fails flush', () async {
    final link = await BluetoothSync.connect('AA:BB');
    messenger.setMockMethodCallHandler(_methods, (call) async {
      if (call.method == 'write') throw PlatformException(code: 'lost');
      return null;
    });
    link.write([1]);
    await expectLater(link.flush(), throwsA(isA<DeviceError>()));
  });

  test('connect failure is unreachable', () async {
    await expectLater(
      BluetoothSync.connect('bad'),
      throwsA(
        isA<DeviceError>().having(
          (e) => e.problem,
          'problem',
          DeviceProblem.unreachable,
        ),
      ),
    );
  });

  test('listen gives incoming links', () async {
    Object? uuid;
    messenger.setMockStreamHandler(
      _accept,
      MockStreamHandler.inline(
        onListen: (args, sink) {
          uuid = args;
          sink.success({'id': 3, 'name': 'Tablet', 'address': 'CC:DD'});
        },
      ),
    );
    final link = await BluetoothSync.listen().first as BluetoothLink;
    expect(uuid, DeviceProtocol.bluetoothUuid);
    expect(link.id, 3);
    expect(link.name, 'Tablet');
    expect(link.address, 'CC:DD');
    expect(calls.last.method, 'start');
  });

  test('scan lists devices as they are found', () async {
    late MockStreamHandlerEventSink sink;
    messenger.setMockStreamHandler(
      _scan,
      MockStreamHandler.inline(onListen: (_, s) => sink = s),
    );
    final lists = <List<NearbyHost>>[];
    final sub = BluetoothSync.scan().listen(lists.add);
    await pumpEventQueue();
    sink
      ..success([
        {'name': 'Mine', 'address': 'AA:01'},
      ])
      ..success([
        {'name': 'Mine', 'address': 'AA:01'},
        {'name': null, 'address': 'AA:02'},
      ]);
    await pumpEventQueue();
    await sub.cancel();
    expect(lists, hasLength(2));
    expect(lists.last.map((h) => h.name), ['Mine', 'AA:02']);
    expect(lists.last.first.address, 'AA:01');
    expect(lists.last.first.device, 'AA:01');
    expect(lists.last.first.port, 0);
  });

  test('ensureReady', () async {
    expect(await BluetoothSync.ensureReady(), isTrue);
  });
}
