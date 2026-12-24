import 'dart:async';
import 'dart:io';

import 'package:clock/clock.dart';
import 'package:encore_sheets/core/library/library.dart';
import 'package:encore_sheets/core/models/score.dart';
import 'package:encore_sheets/core/storage/app_storage.dart';
import 'package:encore_sheets/core/storage/secret_store.dart';
import 'package:encore_sheets/features/backup/places/backup_places.dart';
import 'package:encore_sheets/features/import/cloud/cloud_accounts.dart';
import 'package:encore_sheets/features/import/cloud/cloud_service.dart';
import 'package:encore_sheets/features/sync/cloud/sync_drive.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'memory_drive.dart';

/// A place that couldn't be saved to is tried again by itself.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tmp;
  late MemoryDrive drive;
  late CloudAccount account;
  late BackupPlaces backup;
  late String id;
  late DateTime now;

  /// The network comes back.
  late void Function() online;

  /// What the app does by itself every few seconds.
  late void Function() tick;

  /// Runs [f] with the time [now] and the ticks in the test's hands.
  Future<void> timed(Future<void> Function() f) => runZoned(
    () => withClock(Clock(() => now), f),
    zoneSpecification: ZoneSpecification(
      createTimer: (self, parent, zone, duration, f) {
        if (duration < const Duration(minutes: 1)) {
          return parent.createTimer(zone, duration, f);
        }
        tick = f;
        return parent.createTimer(zone, const Duration(days: 1), () {});
      },
      createPeriodicTimer: (self, parent, zone, period, f) {
        final timer = parent.createPeriodicTimer(
          zone,
          const Duration(days: 1),
          (_) {},
        );
        tick = () => f(timer);
        return timer;
      },
    ),
  );

  BackupPlace place() => backup.byId(id)!;

  /// Something is up for a [wait], and the app looks.
  Future<void> pass(Duration wait) async {
    now = now.add(wait);
    tick();
    await backup.settled();
  }

  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('encore_backup_retry');
    SecretStore.fake = {};
    await AppStorage.init(dir: tmp);
    await Library.load();
    await Library.replaceWith(Library.sample());
    now = DateTime.now();
    drive = MemoryDrive();
    account = await CloudAccounts.shared.add(
      service: CloudService.webDav,
      name: 'me@home',
    );
    backup = BackupPlaces(open: (_) async => drive, metered: () async => false);
    id = backup.add((kind: PlaceKind.cloud, ref: account.id)).id;
    backup.stop();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockStreamHandler(
          const EventChannel('dev.fluttercommunity.plus/connectivity_status'),
          MockStreamHandler.inline(
            onListen: (_, events) => online = () => events.success(['wifi']),
          ),
        );
  });

  tearDown(() async {
    backup.reset();
    await backup.settled();
    await CloudAccounts.shared.remove(account);
    await Library.close();
    AppStorage.reset();
    SecretStore.fake = null;
    for (var i = 0; tmp.existsSync() && i < 20; i++) {
      try {
        await tmp.delete(recursive: true);
      } on FileSystemException {
        await Future<void>.delayed(const Duration(milliseconds: 50));
      }
    }
  });

  test('soon after the network is back, however soon that was', () async {
    await timed(() async {
      backup.start();
      await pumpEventQueue();
      drive.error = const DriveError(DriveProblem.unreachable);
      await pass(const Duration(minutes: 1));
      expect(place().problem, PlaceProblem.offline);

      drive.error = null;
      now = now.add(const Duration(seconds: 10));
      online();
      await pumpEventQueue();
      await backup.settled();
      // Not at once: it was tried a moment ago.
      expect(place().problem, PlaceProblem.offline);
      await pass(const Duration(seconds: 25));
      expect(place().problem, isNull);
      expect(place().last, isNotNull);
    });
  });

  test('also when it came back while the save went on', () async {
    await timed(() async {
      backup.start();
      await pumpEventQueue();
      drive.onWritten = (_) {
        drive.onWritten = null;
        online();
        drive.error = const DriveError(DriveProblem.unreachable);
      };
      await pass(const Duration(minutes: 1));
      expect(place().problem, PlaceProblem.offline);
      drive.error = null;
      await pass(const Duration(seconds: 35));
      expect(place().problem, isNull);
      expect(place().last, isNotNull);
    });
  });

  test('once its account is signed in again, from wherever', () async {
    await timed(() async {
      backup.start();
      await pumpEventQueue();
      drive.error = const DriveError(DriveProblem.auth);
      await pass(const Duration(minutes: 1));
      expect(place().problem, PlaceProblem.signedOut);
      expect(CloudAccounts.shared.byId(account.id)!.signedOut, isTrue);

      drive.error = null;
      CloudAccounts.shared.setSignedOut(account.id, false);
      await backup.settled();
      expect(place().problem, isNull);
      expect(place().last, isNotNull);
    });
  });

  test('one saved by hand only stops asking to sign in', () async {
    backup.change(id, (p) => p.manual = true);
    drive.error = const DriveError(DriveProblem.auth);
    expect(await backup.save(id), isFalse);
    expect(place().problem, PlaceProblem.signedOut);
    drive.error = null;
    CloudAccounts.shared.setSignedOut(account.id, false);
    // As when the app was closed since.
    backup.load();
    expect(place().problem, isNull);
    expect(drive.uploads, isEmpty);
  });

  group('stopped for a moment', () {
    var scores = 900;

    /// Asks for a copy to keep, which [meanwhile] comes in between of.
    Future<bool> keep(Future<void> Function() meanwhile) async {
      // Another file beside the library, or it's done after the first.
      final pdf = 'scores/${scores++}.pdf';
      AppStorage.file(pdf)
        ..createSync(recursive: true)
        ..writeAsStringSync(pdf);
      Library.shared.add(
        Score(id: scores, title: 'New', composer: '', file: pdf),
      );
      late Future<void> done;
      drive.onWritten = (_) {
        drive.onWritten = null;
        done = meanwhile();
      };
      final kept = backup.save(id, keep: DateTime(2026, 2));
      final ok = await kept.timeout(const Duration(seconds: 20));
      await done;
      return ok;
    }

    Future<int> copies() async =>
        (await (await backup.openFolder(place().where)).list()).length;

    test('it goes on after what leaves the library alone', () async {
      var held = false;
      final ok = await keep(
        () => backup.hold(() async => held = true, changed: false),
      );
      expect(held, isTrue);
      expect(ok, isTrue);
      expect(await copies(), greaterThan(0));
    });

    test('but not after a restore, or when it’s stopped too', () async {
      expect(await keep(() => backup.hold(() async {})), isFalse);
      expect(
        await keep(() async {
          final deleting = backup.hold(() async {}, changed: false);
          backup.pause(id);
          await deleting;
        }),
        isFalse,
      );
      // Asked for after it had stopped for the first.
      await backup.resume(id);
      final before = await copies();
      late Future<void> restoring;
      expect(
        await keep(
          () => backup.hold(() async {
            restoring = backup.hold(() async {});
          }, changed: false),
        ),
        isFalse,
      );
      await restoring;
      expect(await copies(), before);
    });
  });
}
