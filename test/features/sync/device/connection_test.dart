import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:encore_sheets/features/sync/device/connection.dart';
import 'package:encore_sheets/features/sync/device/frames.dart';
import 'package:flutter_test/flutter_test.dart';

/// One end of an in-memory pipe.
class PipeEnd implements ByteLink {
  PipeEnd(this._in, this._out);

  final StreamController<List<int>> _in;
  final StreamController<List<int>> _out;

  @override
  Stream<List<int>> get input => _in.stream;

  @override
  void write(List<int> bytes) {
    // Split in odd pieces, as a socket might.
    for (var i = 0; i < bytes.length; i += 7) {
      _out.add(bytes.sublist(i, i + 7 > bytes.length ? bytes.length : i + 7));
    }
  }

  @override
  Future<void> flush() async {}

  @override
  Future<void> close() async => _out.close();
}

// The pipe's ends close the controllers.
// ignore_for_file: close_sinks
(PipeEnd, PipeEnd) pipe() {
  final ab = StreamController<List<int>>();
  final ba = StreamController<List<int>>();
  return (PipeEnd(ba, ab), PipeEnd(ab, ba));
}

void main() {
  test('frames survive being split anywhere', () async {
    final bytes = [
      ...Frame(FrameType.json, Uint8List.fromList([1, 2, 3])).encode(),
      ...Frame(FrameType.chunk, Uint8List(1000)).encode(),
    ];
    final s = Stream<List<int>>.fromIterable([
      for (var i = 0; i < bytes.length; i += 5)
        bytes.sublist(i, i + 5 > bytes.length ? bytes.length : i + 5),
    ]);
    final frames = await s.transform(const FrameReader()).toList();
    expect(frames.map((f) => f.payload.length), [3, 1000]);
  });

  test('requests, replies, large messages and files', () async {
    final (a, b) = pipe();
    final host = DeviceConnection(a);
    final join = DeviceConnection(b);
    final tmp = Directory.systemTemp.createTempSync('encore-conn-');
    final src = File('${tmp.path}/src')
      ..writeAsBytesSync(List.generate(300000, (i) => i % 256));
    join
      ..onRequest = ((m) async => {'echo': m['big']})
      ..onFile = (h) async => h == 'abc' ? src : null;

    final big = 'x' * 100000; // gzipped on the wire
    final r = await host.request({'t': 'ping', 'big': big});
    expect(r['echo'], big);

    final dest = File('${tmp.path}/dest');
    await host.fetchFile('abc', dest);
    expect(dest.readAsBytesSync(), src.readAsBytesSync());

    await expectLater(
      host.fetchFile('nope', File('${tmp.path}/x')),
      throwsA(isA<DeviceError>()),
    );
    await host.close();
    await join.close();
    tmp.deleteSync(recursive: true);
  });

  test('a connection that ends while a request is encoded fails only '
      'that', () async {
    final (a, b) = pipe();
    final c = DeviceConnection(a);
    final other = DeviceConnection(b);
    final failed = expectLater(
      c.request({'t': 'apply', 'big': 'x' * 1000000}),
      throwsA(isA<DeviceError>()),
    );
    await c.close();
    await failed;
    await other.close();
  });

  test('a quiet connection times out', () async {
    final (a, _) = pipe();
    final c = DeviceConnection(
      a,
      idleTimeout: const Duration(milliseconds: 50),
      keepAliveEvery: const Duration(hours: 1),
    );
    await expectLater(c.done, throwsA(isA<DeviceError>()));
  });

  test('a frame that takes long to arrive is waited for, one that stalls '
      'is not', () async {
    final input = StreamController<List<int>>();
    final c = DeviceConnection(
      PipeEnd(input, StreamController<List<int>>()),
      idleTimeout: const Duration(milliseconds: 300),
      keepAliveEvery: const Duration(hours: 1),
    );
    final got = c.messages.first;
    final bytes = Frame(FrameType.json, utf8.encode('{"t":"hello"}')).encode();
    // Longer in all than the time without anything.
    for (final b in bytes) {
      input.add([b]);
      await Future<void>.delayed(const Duration(milliseconds: 25));
    }
    expect((await got)['t'], 'hello');
    expect(c.isOpen, isTrue);
    input.add(bytes.sublist(0, 12));
    await expectLater(c.done, throwsA(isA<DeviceError>()));
  });

  test('a large frame in small pieces is joined once', () async {
    final payload = Uint8List.fromList(
      List.generate(12 * 1024 * 1024, (i) => i % 251),
    );
    final bytes = [
      ...Frame(FrameType.gzJson, payload).encode(),
      ...Frame(FrameType.keepAlive, Uint8List(0)).encode(),
    ];
    final all = Uint8List.fromList(bytes);
    final time = Stopwatch()..start();
    final frames = await const FrameReader()
        .bind(
          Stream.fromIterable([
            for (var i = 0; i < all.length; i += 1000)
              Uint8List.sublistView(
                all,
                i,
                i + 1000 > all.length ? all.length : i + 1000,
              ),
          ]),
        )
        .toList();
    expect(frames.map((f) => f.type), [FrameType.gzJson, FrameType.keepAlive]);
    expect(frames.first.payload, payload);
    // Copying it all again for each piece takes minutes.
    expect(time.elapsed, lessThan(const Duration(seconds: 15)));
  });
}
