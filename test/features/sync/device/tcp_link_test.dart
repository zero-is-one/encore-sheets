import 'dart:io';
import 'dart:typed_data';

import 'package:encore_sheets/features/sync/device/connection.dart';
import 'package:encore_sheets/features/sync/device/tcp_link.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('closing does not wait for a device that takes nothing more', () async {
    final server = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
    final accepted = server.first;
    final link = await TcpLink.connect('127.0.0.1', server.port);
    // Never read from.
    final other = await accepted;
    addTearDown(() async {
      other.destroy();
      await server.close();
    });
    link.write(Uint8List(64 << 20));
    await link.close().timeout(const Duration(seconds: 10));
  });

  test('devices talk over a socket, also during a large file', () async {
    final server = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
    final accepted = server.first;
    final link = await TcpLink.connect('127.0.0.1', server.port);
    // Keep-alives all the time, so many fall within a flush.
    const often = Duration(microseconds: 200);
    final host = DeviceConnection(
      TcpLink(await accepted),
      keepAliveEvery: often,
    );
    final join = DeviceConnection(link, keepAliveEvery: often);
    final tmp = Directory.systemTemp.createTempSync('encore-tcp-');
    addTearDown(() async {
      await host.close();
      await join.close();
      await server.close();
      tmp.deleteSync(recursive: true);
    });

    host.onRequest = (m) async => {'echo': m['x']};
    expect((await join.request({'t': 'ping', 'x': 3}))['echo'], 3);

    final src = File('${tmp.path}/src')
      ..writeAsBytesSync(List.generate(20 << 20, (i) => i % 251));
    host.onFile = (_) async => src;
    final dest = File('${tmp.path}/dest');
    await Future.wait([
      join.fetchFile('a', dest),
      join.fetchFile('a', File('${tmp.path}/dest2')),
    ]);
    expect(dest.readAsBytesSync(), src.readAsBytesSync());
    expect(host.isOpen && join.isOpen, isTrue);
  });
}
