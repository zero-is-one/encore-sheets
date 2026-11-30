import 'dart:convert';
import 'dart:io';

import 'package:encore_sheets/features/sync/library_merge.dart';
import 'package:encore_sheets/features/sync/nearby/json_channel.dart';
import 'package:encore_sheets/features/sync/nearby/nearby_sync.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('ChannelPeer reads the other device\'s manifest and PDFs', () async {
    final server = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
    final manifest = SyncManifest(
      scores: {
        'x': SyncItem(
          uid: 'x',
          updatedAt: DateTime.utc(2026),
          data: const {'title': 'Minuet'},
          pdf: 'abc',
        ),
      },
    );
    final big = List<int>.generate(300000, (i) => i % 251);
    server.listen((s) async {
      final ch = JsonChannel(s);
      while (true) {
        final m = await ch.next();
        if (m['t'] == 'manifest') {
          ch.send({'t': 'manifest', 'm': manifest.toJson()});
        } else if (m['t'] == 'pdf') {
          ch.send(
            m['uid'] == 'x'
                ? {'t': 'pdf', 'b64': base64.encode(big)}
                : {'t': 'error'},
          );
        } else {
          await ch.close();
          return;
        }
      }
    });

    final socket = await Socket.connect(
      InternetAddress.loopbackIPv4,
      server.port,
    );
    addTearDown(socket.destroy);
    final ch = JsonChannel(socket);
    final peer = ChannelPeer(ch);
    expect(peer.writable, isFalse);
    final m = await peer.readManifest();
    expect(m!.scores['x']!.data['title'], 'Minuet');
    expect(await peer.readPdf('x'), big);
    await expectLater(peer.readPdf('y'), throwsA(isA<SocketException>()));
    ch.send({'t': 'done'});
    await ch.close();
    await server.close();
  });

  test('joining needs a 6-digit code', () async {
    await expectLater(
      NearbySync.shared.join('12'),
      throwsA(isA<FormatException>()),
    );
  });
}
