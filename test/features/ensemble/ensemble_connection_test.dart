import 'dart:convert';
import 'dart:io';

import 'package:encore_sheets/features/ensemble/ensemble_protocol.dart';
import 'package:encore_sheets/features/ensemble/ensemble_session.dart';
import 'package:flutter_test/flutter_test.dart';

import 'ensemble_helpers.dart';

void main() {
  late Ensemble leader;
  late Ensemble follower;
  late FlakyWifi wifi;

  setUp(() async {
    leader = Ensemble.separate(timing: quick, finder: nowhere);
    follower = Ensemble.separate(timing: quick, finder: nowhere);
    await leader.lead();
    wifi = await FlakyWifi.between(leader.port!);
  });

  tearDown(() async {
    await follower.leave();
    await leader.leave();
    await wifi.close();
  });

  Future<void> join() async {
    await joinVia(follower, leader, wifi.port);
    await until(() => leader.peers.length == 1);
  }

  test('a connection that goes silent is noticed on both sides', () async {
    await join();
    wifi.frozen = true;
    await until(() => follower.away && !leader.peers.single.connected);
    // Still in the session, and still listed.
    expect(follower.role, EnsembleRole.follow);
    expect(follower.code, leader.code);
    expect(follower.connection, EnsembleConnection.reconnecting);
    await until(() => follower.connection == EnsembleConnection.lost);
  });

  test('a quiet session stays connected', () async {
    await join();
    await Future<void>.delayed(quick.lost * 3);
    expect(follower.away, isFalse);
    expect(leader.peers.single.connected, isTrue);
  });

  test('comes back by itself, to where the leader is by then', () async {
    await join();
    final moved = <EnsembleState>[];
    follower.onLeaderMoved = moved.add;
    leader.publish((title: 'Prelude', uid: 'u1', page: 1));
    await until(() => moved.isNotEmpty);
    wifi.frozen = true;
    await until(() => follower.away);
    leader.publish((title: 'Fugue', uid: 'u2', page: 5));
    wifi.frozen = false;
    await until(() => !follower.away && moved.length > 1);
    expect(moved.last, (title: 'Fugue', uid: 'u2', page: 5));
    // The same player, not a second one.
    expect(leader.peers, hasLength(1));
    expect(leader.peers.single.connected, isTrue);
  });

  test('a player back before the leader noticed is listed once', () async {
    await join();
    follower.report(const PeerStatus(name: '', page: 3, pages: 9));
    await until(() => leader.peers.single.status.pages == 9);
    // (Back within milliseconds: too quick to look for.)
    var dropped = false;
    follower.addListener(() => dropped = dropped || follower.away);
    wifi.cut();
    await until(() => dropped && !follower.away);
    await until(() => leader.peers.any((p) => p.connected));
    expect(leader.peers, hasLength(1));
    expect(leader.peers.single.status.page, 3);
  });

  test('an app the system stopped for a while is not taken for gone', () async {
    await join();
    // Both are stopped here: their timers and what they would have sent.
    sleep(quick.lost * 2);
    await Future<void>.delayed(quick.lost);
    expect(follower.away, isFalse);
    expect(leader.peers.single.connected, isTrue);
    // The port still answers, so the session was not opened anew.
    expect(wifi.to, leader.port);
  });

  test('leaving on purpose takes the player off the list', () async {
    await join();
    await follower.leave();
    await until(() => leader.peers.isEmpty);
    expect(follower.role, EnsembleRole.none);
  });

  test('End session ends it for the player too, with no retrying', () async {
    await join();
    await leader.leave();
    await until(() => follower.role == EnsembleRole.none);
    expect(follower.away, isFalse);
  });

  test('a player who was away when it ended is told on return', () async {
    await join();
    wifi.frozen = true;
    await until(() => follower.away && !leader.peers.single.connected);
    await leader.leave();
    expect(follower.role, EnsembleRole.follow);
    wifi.frozen = false;
    await until(() => follower.role == EnsembleRole.none);
  });

  test('leaving while reconnecting stops the retries', () async {
    await join();
    wifi.frozen = true;
    await until(() => follower.away);
    await follower.leave();
    wifi.frozen = false;
    await Future<void>.delayed(const Duration(milliseconds: 400));
    expect(follower.role, EnsembleRole.none);
    expect(leader.peers.where((p) => p.connected), isEmpty);
  });

  test('a wrong code is refused', () async {
    final went = await follower.join(
      'ZZZZ',
      addresses: ['127.0.0.1'],
      port: leader.port,
    );
    expect(went, EnsembleJoin.notFound);
    expect(leader.peers, isEmpty);
  });

  test('a code alone finds the session on the network', () async {
    final l = Ensemble.separate(timing: quick);
    final f = Ensemble.separate(timing: quick);
    await l.lead();
    expect(await f.join(l.code!.toLowerCase()), EnsembleJoin.joined);
    await f.leave();
    await l.leave();
    expect(await f.join('QQQQ'), EnsembleJoin.notFound);
  });

  group('an older version', () {
    /// What the leader answers to [hello].
    Future<Map<String, Object?>> answerTo(Map<String, Object?> hello) async {
      final s = await Socket.connect('127.0.0.1', leader.port!);
      s.write(
        '${jsonEncode({'t': 'hello', 'name': 'Old tablet', ...hello})}\n',
      );
      final line = await s
          .cast<List<int>>()
          .transform(utf8.decoder)
          .transform(const LineSplitter())
          .firstWhere((l) => (jsonDecode(l) as Map)['t'] != 'ping');
      s.destroy();
      return (jsonDecode(line) as Map).cast();
    }

    test('that sends no session code is not let in', () async {
      final old = await answerTo({});
      expect((old['t'], old['why']), ('refused', 'update'));
      final silent = await answerTo({'v': 2, 'min': 1});
      expect((silent['t'], silent['why']), ('refused', 'code'));
      expect(leader.peers, isEmpty);
    });

    test('that knows the code still comes in', () async {
      final welcome = await answerTo({'v': 2, 'min': 1, 'code': leader.code});
      expect(welcome['t'], 'welcome');
    });

    test('that leads needs an update', () async {
      final server = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
      server.listen((s) {
        s.listen((_) {});
        s.write('${jsonEncode({'t': 'welcome', 'name': 'Old leader'})}\n');
      });
      final went = await follower.join(
        'K7QM',
        addresses: ['127.0.0.1'],
        port: server.port,
      );
      expect(went, EnsembleJoin.update);
      await server.close();
    });

    test('too old or too new to play with says so', () async {
      final server = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
      server.listen((s) {
        s.listen((_) {});
        s.write('${jsonEncode({'t': 'welcome', 'v': 99, 'min': 98})}\n');
      });
      final went = await follower.join(
        'K7QM',
        addresses: ['127.0.0.1'],
        port: server.port,
      );
      expect(went, EnsembleJoin.update);
      expect(follower.role, EnsembleRole.none);
      await server.close();
    });
  });

  test('QR links carry addresses; links with only a code still work', () {
    const full = EnsembleInvite('K7QM', addresses: ['192.168.1.5'], port: 5000);
    final read = EnsembleInvite.parse(full.link)!;
    expect(read.code, 'K7QM');
    expect(read.addresses, ['192.168.1.5']);
    expect(read.port, 5000);
    final old = EnsembleInvite.parse('encore://ensemble/K7QM')!;
    expect((old.code, old.direct), ('K7QM', false));
    expect(EnsembleInvite.parse(' k7qm ')!.code, 'K7QM');
    expect(
      EnsembleInvite.parse('encore://ensemble/K7QM?a=x&p=1')!.direct,
      false,
    );
    expect(EnsembleInvite.parse('https://example.com'), isNull);
  });
}
