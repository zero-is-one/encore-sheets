import 'dart:convert';
import 'dart:io';

import 'package:encore_sheets/core/net/lan_beacon.dart';
import 'package:flutter_test/flutter_test.dart';

/// Finding a device while sending fails. More than a datagram holds fails
/// like having no network does; an error nobody handles fails the test.
void main() {
  final tooMuch = 'x' * 70000;

  test('a question that cannot be sent finds nobody', () async {
    final found = await LanBeacon.find(
      port: 47999,
      prefix: 'TEST',
      code: tooMuch,
      tries: 1,
    );
    expect(found, isNull);
  });

  test('a reply that cannot be sent does not end the answering', () async {
    final free = await RawDatagramSocket.bind(InternetAddress.anyIPv4, 0);
    final port = free.port;
    free.close();
    final beacon = await LanBeacon.answer(
      port: port,
      prefix: 'TEST',
      code: '1234',
      payload: tooMuch,
    );
    addTearDown(beacon.close);
    final asking = await RawDatagramSocket.bind(
      InternetAddress.loopbackIPv4,
      0,
    );
    addTearDown(asking.close);
    asking.send(utf8.encode('TEST?1234'), InternetAddress.loopbackIPv4, port);
    await Future<void>.delayed(const Duration(milliseconds: 500));
    // Still listening: the port is taken.
    await expectLater(
      RawDatagramSocket.bind(
        InternetAddress.anyIPv4,
        port,
        reuseAddress: false,
      ),
      throwsA(isA<SocketException>()),
    );
  });
}
