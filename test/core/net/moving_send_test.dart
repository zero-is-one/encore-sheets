import 'dart:async';
import 'dart:io';

import 'package:encore_sheets/core/net/moving_send.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  // The test framework answers every request itself otherwise.
  setUpAll(() => HttpOverrides.global = null);

  const quiet = Duration(milliseconds: 300);
  const step = Duration(milliseconds: 100);

  test('a slow transfer goes on while it moves', () async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => server.close(force: true));
    server.listen((r) async {
      r.response.bufferOutput = false;
      for (var i = 0; i < 8; i++) {
        await Future<void>.delayed(step);
        r.response.add([i]);
      }
      await r.response.close();
    });
    final client = http.Client();
    addTearDown(client.close);
    final r = await getWhileMoving(
      client,
      Uri.parse('http://127.0.0.1:${server.port}/'),
      quiet,
    );
    expect(r.bodyBytes, [0, 1, 2, 3, 4, 5, 6, 7]);
  });

  test('a slow upload arrives whole', () async {
    final client = MockClient.streaming((request, body) async {
      final sent = await body.toBytes();
      return http.StreamedResponse(
        Stream.value(sent),
        200,
        headers: request.headers,
      );
    });
    final request = http.StreamedRequest('PUT', Uri.parse('http://x/'))
      ..headers['a'] = 'b';
    unawaited(Stream.periodic(step, (i) => [i]).take(8).pipe(request.sink));
    final r = await sendWhileMoving(client, request, quiet);
    expect(await r.stream.toBytes(), [0, 1, 2, 3, 4, 5, 6, 7]);
    expect(r.headers['a'], 'b');
  });

  test('one that stops moving is given up', () async {
    final client = MockClient.streaming((_, _) => Completer<Never>().future);
    await expectLater(
      sendWhileMoving(
        client,
        http.Request('GET', Uri.parse('http://x/')),
        step,
      ),
      throwsA(isA<TimeoutException>()),
    );
    final stuck = MockClient.streaming(
      (_, _) async =>
          http.StreamedResponse(StreamController<List<int>>().stream, 200),
    );
    await expectLater(
      getWhileMoving(stuck, Uri.parse('http://x/'), step),
      throwsA(isA<TimeoutException>()),
    );
  });

  test('an answer that stands still is given up, read or piped', () async {
    http.StreamedResponse stalled() => whileArriving(
      http.StreamedResponse(
        (StreamController<List<int>>()..add([1])).stream,
        200,
      ),
      quiet,
    );
    await expectLater(
      stalled().stream.toBytes(),
      throwsA(isA<http.ClientException>()),
    );
    final dir = Directory.systemTemp.createTempSync('encore_net');
    addTearDown(() => dir.deleteSync(recursive: true));
    await expectLater(
      stalled().stream.pipe(File('${dir.path}/f').openWrite()),
      throwsA(isA<TimeoutException>()),
    );
  });
}
