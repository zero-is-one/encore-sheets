import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:encore_sheets/core/app_work.dart';
import 'package:encore_sheets/core/keep_awake.dart';
import 'package:encore_sheets/core/library/library.dart';
import 'package:encore_sheets/core/library/library_import.dart';
import 'package:encore_sheets/core/models/score_section.dart';
import 'package:encore_sheets/core/storage/app_storage.dart';
import 'package:encore_sheets/features/sync/device/connection.dart';
import 'package:encore_sheets/features/sync/device/device_host.dart';
import 'package:encore_sheets/features/sync/device/device_joiner.dart';
import 'package:encore_sheets/features/sync/device/protocol.dart';
import 'package:encore_sheets/features/sync/device/remote_peer.dart';
import 'package:encore_sheets/features/sync/engine/snapshot_ops.dart';
import 'package:encore_sheets/features/sync/local/section_stamper.dart';
import 'package:encore_sheets/features/sync/model/snapshot.dart';
import 'package:encore_sheets/features/sync/model/sync_memory.dart';
import 'package:encore_sheets/features/sync/model/sync_options.dart';
import 'package:encore_sheets/features/sync/model/sync_plan.dart';
import 'package:encore_sheets/features/sync/run/peer_memory.dart';
import 'package:encore_sheets/features/sync/run/sync_peer.dart';
import 'package:encore_sheets/features/sync/run/sync_session.dart';
import 'package:flutter_test/flutter_test.dart';

import '../run/sync_session_test.dart' show Prompter, pen;
import 'connection_test.dart' show pipe;

/// How a joining device's sync ends.
typedef End = Future<void> Function(DeviceJoiner joiner, DeviceConnection host);

/// A joining device held in memory, over a real connection.
class FakeJoiner {
  Snapshot library = Snapshot();
  String? mark;
  SyncMemory? memory;

  /// Says nothing landed (an app that stopped halfway).
  bool drops = false;

  /// The connection goes once the changes are made.
  bool goes = false;

  /// Asks for the files of the changes, one by one ([got] hears of each),
  /// before making them.
  void Function(int files)? got;

  DeviceConnection connect() {
    final (a, b) = pipe();
    late final DeviceConnection conn;
    conn = DeviceConnection(b)
      ..onRequest = (m) async {
        switch (m['t']) {
          case 'snapshot':
            return {'s': library.toJson(), 'mark': ?mark};
          case 'apply':
            final plan = SidePlan.fromJson((m['plan']! as Map).cast());
            if (got case final got?) {
              for (final (i, f) in plan.files.keys.indexed) {
                final to = File('${AppStorage.root!.path}/got-$i');
                await conn.fetchFile(f, to);
                got(i + 1);
              }
            }
            if (!drops) applyToSnapshot(library, plan);
            if (goes) throw StateError('gone');
            return {'has': fingerprintsOf(library).toJson()};
          case 'remember':
            mark = m['mark']! as String;
            memory = SyncMemory.fromJson((m['memory']! as Map).cast());
        }
        return {};
      };
    addTearDown(conn.close);
    return DeviceConnection(a);
  }
}

void main() {
  late Directory tmp;

  setUp(() async {
    tmp = Directory.systemTemp.createTempSync('encore-device-');
    await AppStorage.init(dir: tmp);
    await Library.load();
    SectionStamper.install();
    await Library.shared.importPdf(
      Uint8List.fromList(List.generate(2000, (i) => i % 251)),
      fileName: 'Piece.pdf',
      pages: 3,
    );
    await draw([pen(.1)]);
  });

  tearDown(() async {
    await AppStorage.flush();
    await Library.close();
    AppStorage.reset();
    tmp.deleteSync(recursive: true);
  });

  Future<SyncSession> sync(FakeJoiner other) async {
    final s = SyncSession(
      RemoteDevicePeer(other.connect(), name: 'Anna', device: 'anna'),
      SyncRules.defaults(SyncMode.device),
    );
    addTearDown(s.dispose);
    await s.prepare();
    await s.run(Prompter());
    expect(s.failure, isNull);
    return s;
  }

  test('both devices remember the sync', () async {
    final other = FakeJoiner();
    await sync(other);
    final mine = PeerMemory.of('device-anna')!;
    expect(other.mark, mine.mark);
    expect(other.memory!.sameAs(mine.memory), isTrue);
    expect(
      mine.memory.inkWas(Library.shared.scores.single.uid, '0'),
      isNotNull,
    );

    // The other device lost its record: nothing is taken as known.
    final lost = RemoteDevicePeer(
      (FakeJoiner()..library = other.library).connect(),
      name: 'Anna',
      device: 'anna',
    );
    await lost.snapshot((_) {}, (_, _) {});
    expect(lost.follows(mine.mark), isFalse);
    await lost.conn.close();
  });

  test('stopped here while files are sent, it stops at the next one', () async {
    for (final n in [100, 200]) {
      await Library.shared.importPdf(
        Uint8List.fromList(List.generate(2000, (i) => i % n)),
        fileName: 'Piece $n.pdf',
        pages: 3,
      );
    }
    final other = FakeJoiner();
    final s = SyncSession(
      RemoteDevicePeer(other.connect(), name: 'Anna', device: 'anna'),
      SyncRules.defaults(SyncMode.device),
    );
    addTearDown(s.dispose);
    var sent = 0;
    other.got = (files) {
      sent = files;
      s.cancel();
    };
    await s.prepare();
    await s.run(Prompter());
    expect(s.phase, SyncPhase.cancelled);
    expect(sent, 1);
    expect(other.library.scores, isEmpty);
  });

  test('what the other device didn\'t save isn\'t remembered', () async {
    final other = FakeJoiner();
    await sync(other);
    final uid = Library.shared.scores.single.uid;
    final was = PeerMemory.of('device-anna')!.memory.inkWas(uid, '0');
    await draw([pen(.1), pen(.4)]);
    other.drops = true;
    await sync(other);
    expect(PeerMemory.of('device-anna')!.memory.inkWas(uid, '0'), was);
  });

  test('what was sent before the connection went isn\'t remembered as it '
      'was', () async {
    final other = FakeJoiner();
    await sync(other);
    void title(String t) =>
        Library.shared.update(Library.shared.scores.single.copyWith(title: t));
    final before = Library.shared.scores.single.title;
    title('Changed');
    other.goes = true;
    final s = SyncSession(
      RemoteDevicePeer(other.connect(), name: 'Anna', device: 'anna'),
      SyncRules.defaults(SyncMode.device),
    );
    addTearDown(s.dispose);
    await s.prepare();
    await s.run(Prompter());
    expect(s.phase, SyncPhase.failed);
    title(before);
    other.goes = false;
    await sync(other);
    expect(Library.shared.scores.single.title, before);
    expect(other.library.scores.values.single.title, before);
  });

  test('joining: a score edited since the host read it is not replaced, '
      'and the host reads it again', () async {
    final (a, b) = pipe();
    final host = DeviceConnection(a)
      ..onRequest = (_) async => {'t': 'pair', 'code': '1', 'device': 'st'};
    final joiner = DeviceJoiner();
    await joiner.join(b);
    final peer = RemoteDevicePeer(host, name: 'Anna', device: 'anna');
    Future<void> title(String name) async {
      final snap = await peer.snapshot((_) {}, (_, _) {});
      final score = snap.scores.values.single;
      final details = score.sections[ScoreSection.details]!;
      final plan = SidePlan()
        ..ops.add(
          PutScore(
            score.copyWith(
              sections: {
                ScoreSection.details: SectionValue(
                  at: DateTime.utc(2027),
                  data: {
                    ...details.data! as Map<String, Object?>,
                    'title': name,
                  },
                ),
              },
            ),
            isNew: false,
          ),
        );
      if (name == 'Late') {
        // Its marks go with the details.
        AppStorage.write('marks/${Library.shared.scores.single.id}', {
          'bookmarks': [
            {'title': 'Coda', 'page': 0},
          ],
        });
      }
      await peer.apply(plan, (_) => null, (_) {}, (_, _) {});
    }

    await expectLater(title('Late'), throwsA(isA<SyncConflict>()));
    final s = Library.shared.scores.single;
    expect(s.title, isNot('Late'));
    expect(AppStorage.read('marks/${s.id}'), isNotNull);
    await title('Again');
    expect(Library.shared.scores.single.title, 'Again');
    await joiner.cancel();
    joiner.dispose();
    await host.close();
  });

  /// This device joined to a host that has the same library: itself.
  Future<(DeviceHost, DeviceJoiner)> joined() async {
    final (a, b) = pipe();
    final host = DeviceHost()..phase = HostPhase.waiting;
    final joiner = DeviceJoiner();
    unawaited(host.accept(a));
    await joiner.join(b);
    host.decide(ok: true);
    while (host.session == null) {
      await Future<void>.delayed(const Duration(milliseconds: 1));
    }
    return (host, joiner);
  }

  test('two devices that match already: done, on both', () async {
    final (host, joiner) = await joined();
    var heard = 0;
    host.addListener(() => heard++);
    expect(host.settled, isFalse);
    await host.session!.prepare();
    expect(host.session!.preview!.changes, 0);
    expect(host.settled, isTrue);
    expect(heard, 1);
    // Options may still be changed.
    expect(joiner.phase, JoinPhase.syncing);
    await host.finish();
    await Future<void>.delayed(Duration.zero);
    expect(joiner.phase, JoinPhase.done);
    expect(joiner.failure, isNull);
    joiner.dispose();
  });

  test('a finished sync isn\'t under way any more', () async {
    final (host, joiner) = await joined();
    await host.session!.prepare();
    await host.session!.run(Prompter());
    expect(host.session!.phase, SyncPhase.done);
    expect(host.phase, HostPhase.connected);
    expect(host.settled, isTrue);
    await host.finish();
    joiner.dispose();
  });

  test('a sync stopped on the host: the joining device hears why', () async {
    final (host, joiner) = await joined();
    final prepared = host.session!.prepare();
    host.session!.cancel();
    await prepared;
    await Future<void>.delayed(Duration.zero);
    expect(host.session!.phase, SyncPhase.cancelled);
    expect(joiner.phase, JoinPhase.failed);
    expect(joiner.failure, isA<SyncCancelled>());
    await host.finish();
    joiner.dispose();
  });

  test('joining: a host that doesn\'t say why it ended', () async {
    final (a, b) = pipe();
    final host = DeviceConnection(a)
      ..onRequest = (_) async => {'t': 'pair', 'code': '1', 'device': 'st'};
    final joiner = DeviceJoiner();
    await joiner.join(b);
    host.send({'t': 'done', 'ok': false});
    await Future<void>.delayed(Duration.zero);
    expect(
      joiner.failure,
      isA<DeviceError>().having(
        (e) => e.problem,
        'problem',
        DeviceProblem.ended,
      ),
    );
    joiner.dispose();
    await host.close();
  });

  test('joining: the screen stays on while the host syncs', () async {
    var awake = false;
    KeepAwake.toggle = (on) async => awake = on;
    addTearDown(KeepAwake.resetToggle);
    Future<void> heard() => Future<void>.delayed(Duration.zero);
    Future<(DeviceJoiner, DeviceConnection)> joined({bool on = true}) async {
      final (a, b) = pipe();
      final host = DeviceConnection(a)
        ..onRequest = (_) async => {'t': 'pair', 'code': '1', 'device': 'st'};
      final joiner = DeviceJoiner(keepScreenOn: () => on);
      await joiner.join(b);
      expect(awake, isFalse);
      host.send({'t': 'accepted'});
      await heard();
      expect(joiner.phase, JoinPhase.syncing);
      expect(awake, on);
      expect(AppWork.busy, isTrue);
      return (joiner, host);
    }

    for (final end in <End>[
      (_, host) async => host.send({'t': 'done', 'ok': true}),
      (_, host) async => host.send({'t': 'done', 'ok': false}),
      (_, host) => host.close(),
      (joiner, _) => joiner.cancel(),
      (joiner, _) async => joiner.dispose(),
    ].indexed) {
      final (joiner, host) = await joined(on: end.$1 != 1);
      await end.$2(joiner, host);
      await heard();
      expect(awake, isFalse, reason: '${end.$1}');
      expect(AppWork.busy, isFalse, reason: '${end.$1}');
      if (end.$1 != 4) joiner.dispose();
      await host.close();
    }
  });

  test('joining: gives its mark, says what it has, remembers', () async {
    final (a, b) = pipe();
    final host = DeviceConnection(a);
    final hello = Completer<Map<String, Object?>>();
    host.onRequest = (m) async {
      hello.complete(m);
      return {'t': 'pair', 'code': '1234', 'name': 'Studio', 'device': 'st'};
    };
    final joiner = DeviceJoiner();
    await joiner.join(b);
    expect((await hello.future)['v'], DeviceProtocol.version);
    expect(DeviceProtocol.version, 5);

    final uid = Library.shared.scores.single.uid;
    final first = await host.request({'t': 'snapshot'});
    expect(first['mark'], isNull);
    final snap = Snapshot.fromJson((first['s']! as Map).cast());
    final score = snap.scores[uid]!;
    final plan = SidePlan()
      ..ops.add(
        PutScore(
          SideScore(
            uid: uid,
            title: score.title,
            sections: {
              for (final e in score.sections.entries)
                if (e.value.inkKeys.isNotEmpty)
                  e.key: SectionValue(
                    at: DateTime.utc(2027),
                    data: {
                      '0': [pen(.7)],
                    },
                  ),
            },
          ),
          isNew: false,
        ),
      );
    final r = await host.request({'t': 'apply', 'plan': plan.toJson()});
    final has = SyncMemory.fromJson((r['has']! as Map).cast());
    applyToSnapshot(snap, plan);
    expect(has.scores[uid], fingerprintsOf(snap).scores[uid]);

    await host.request({'t': 'remember', 'mark': 'm1', 'memory': has.toJson()});
    expect((await host.request({'t': 'snapshot'}))['mark'], 'm1');
    expect(PeerMemory.of('device-st')!.memory.sameAs(has), isTrue);

    // Changes the host may not hear about: they aren't known on both sides.
    final again = SidePlan()
      ..ops.add(
        PutScore(
          SideScore(
            uid: uid,
            title: score.title,
            sections: {
              ScoreSection.annotations: SectionValue(
                at: DateTime.utc(2028),
                data: {
                  '0': [pen(.8)],
                },
              ),
            },
          ),
          isNew: false,
        ),
      );
    await host.request({'t': 'apply', 'plan': again.toJson()});
    final now = PeerMemory.of('device-st')!;
    expect(now.mark, 'm1');
    expect(now.memory.inkWas(uid, '0'), isNull);
    expect(now.memory.inkWas(uid, '1'), has.inkWas(uid, '1'));
    await joiner.cancel();
    joiner.dispose();
    await host.close();
  });
}

Future<void> draw(List<Object?> page) async {
  AppStorage.write('ink/${Library.shared.scores.single.id}', {'0': page});
  await AppStorage.flush();
}
