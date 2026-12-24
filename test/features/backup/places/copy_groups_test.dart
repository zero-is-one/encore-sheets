import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:encore_sheets/core/device_id.dart';
import 'package:encore_sheets/features/backup/places/backup_folder.dart';
import 'package:encore_sheets/features/backup/places/backup_places.dart';
import 'package:encore_sheets/features/backup/places/copy_groups.dart';
import 'package:encore_sheets/features/backup/places/folder_drive.dart';
import 'package:encore_sheets/features/sync/cloud/sync_drive.dart';
import 'package:flutter_test/flutter_test.dart';

import 'memory_drive.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('a place moved to another account shows only what is there', () async {
    final tmp = await Directory.systemTemp.createTemp('copies');
    addTearDown(() => tmp.delete(recursive: true));
    final old = Completer<void>();
    final places = BackupPlaces(
      open: (where) async {
        if (where.ref == 'old') await old.future;
        return FolderDrive(Directory('${tmp.path}/${where.ref}'));
      },
    );
    for (final ref in ['old', 'new']) {
      final folder = BackupFolder(FolderDrive(Directory('${tmp.path}/$ref')));
      await folder.open();
      await folder.add(
        BackupCopy(
          deviceId: ref,
          deviceName: ref,
          made: DateTime(2026),
          scores: 1,
          setlists: 0,
          files: const [],
        ),
      );
    }
    final p = places.add((kind: PlaceKind.cloud, ref: 'old'));
    final finder = CopyFinder(places);
    addTearDown(finder.dispose);
    final looking = finder.lookIn(p);
    p.where = (kind: PlaceKind.cloud, ref: 'new');
    final moved = finder.lookIn(p);
    await moved;
    old.complete();
    await looking;
    expect(finder.of(p.id).single.deviceId, 'new');
  });

  test('a copy deleted while the places are looked in is gone after', () async {
    final slow = MemoryDrive();
    final here = MemoryDrive();
    final wait = Completer<void>();
    final places = BackupPlaces(
      open: (where) async {
        if (where.kind == PlaceKind.device) return here;
        await wait.future;
        return slow;
      },
    );
    final folder = BackupFolder(here);
    await folder.open();
    final kept = BackupCopy(
      deviceId: DeviceId.current,
      deviceName: 'Here',
      made: DateTime(2026),
      scores: 1,
      setlists: 0,
      kept: true,
      files: const [],
    );
    await folder.add(kept);
    places.add((kind: PlaceKind.cloud, ref: 'slow'));
    final finder = CopyFinder(places);
    addTearDown(finder.dispose);
    final looking = finder.look();
    await pumpEventQueue();
    expect(finder.of('device'), hasLength(1));
    await folder.remove([kept]);
    unawaited(finder.look());
    wait.complete();
    await looking;
    expect(finder.of('device'), isEmpty);
  });

  BackupPlace place(PlaceKind kind, String ref) => BackupPlace(
    id: ref,
    where: (kind: kind, ref: ref),
    since: DateTime(2026),
  );

  BackupCopy copy(DateTime made, {bool kept = false, String? device}) =>
      BackupCopy(
        deviceId: device ?? DeviceId.current,
        deviceName: device ?? 'Here',
        made: made,
        scores: 1,
        setlists: 0,
        files: const [],
        kept: kept,
      );

  test('one copy in several places is one row', () {
    final drive = place(PlaceKind.cloud, 'drive');
    final here = place(PlaceKind.device, '');
    final groups = groupCopies({
      drive: [
        copy(DateTime(2026, 12, 16, 10)),
        copy(DateTime(2026, 12, 13, 18)),
        copy(DateTime(2026, 11, 2), kept: true),
      ],
      here: [
        copy(DateTime(2026, 12, 16, 10, 2)),
        copy(DateTime(2026, 12, 13, 18, 5)),
        copy(DateTime(2026, 12, 6, 18)),
        copy(DateTime(2026, 11, 2), kept: true),
      ],
    });
    expect(
      [for (final g in groups) (g.kind, g.at.length)],
      [
        (CopyKind.latest, 2),
        (CopyKind.kept, 2),
        (CopyKind.checkpoint, 2),
        (CopyKind.checkpoint, 1),
      ],
    );
    // The one that needs no download.
    expect(groups.first.nearest.place.kind, PlaceKind.device);
    expect(groups.first.copy.made, DateTime(2026, 12, 16, 10, 2));
  });

  test('two copies one place has of a day are two rows', () {
    final here = [
      copy(DateTime(2026, 12, 16, 18)),
      // A backup after a restore, and the library from before it.
      copy(DateTime(2026, 12, 13, 18)),
      copy(DateTime(2026, 12, 13, 17, 50)),
    ];
    final drive = [copy(DateTime(2026, 12, 13, 17, 51))];
    final groups = groupCopies({
      place(PlaceKind.device, ''): here,
      place(PlaceKind.cloud, 'drive'): drive,
    });
    expect(
      [
        for (final g in groups) [for (final a in g.at) a.copy],
      ],
      [
        [here[0]],
        [here[1]],
        [drive[0], here[2]],
      ],
    );
  });

  test('backups made by hand on one day are each a row, and one that lacks '
      'changes isn’t the latest', () {
    final hand = place(PlaceKind.cloud, 'hand')..manual = true;
    final copies = [
      copy(DateTime(2026, 12, 16, 12)),
      copy(DateTime(2026, 12, 16, 11)),
      copy(DateTime(2026, 12, 16, 10)),
    ];
    List<(CopyKind, int)> rows(Map<BackupPlace, List<BackupCopy>> found) => [
      for (final g in groupCopies(found)) (g.kind, g.at.length),
    ];
    const old = (CopyKind.checkpoint, 1);
    expect(rows({hand: copies}), [(CopyKind.latest, 1), old, old]);
    expect(
      rows({
        hand: copies,
        place(PlaceKind.device, ''): [copy(DateTime(2026, 12, 16, 18))],
      }),
      [(CopyKind.latest, 1), old, old, old],
    );
  });

  test('a place that fell behind has no latest; another device has its '
      'own, after this one’s', () {
    final groups = groupCopies({
      place(PlaceKind.cloud, 'a'): [
        copy(DateTime(2026, 12, 16)),
        copy(DateTime(2026, 12, 17), device: 'other'),
      ],
      place(PlaceKind.cloud, 'b'): [copy(DateTime(2026, 12, 2))],
    });
    expect(
      [for (final g in groups) (g.kind, g.ofThisDevice)],
      [
        (CopyKind.latest, true),
        (CopyKind.latest, false),
        (CopyKind.checkpoint, true),
      ],
    );
  });

  test('one dated later than now is never the latest', () async {
    DateTime day(int d) => DateTime.now().add(Duration(days: d));
    final copies = [copy(day(3)), copy(day(-1)), copy(day(-9))];
    final groups = groupCopies({place(PlaceKind.cloud, 'a'): copies});
    expect(
      [for (final g in groups) (g.kind, g.copy)],
      [
        (CopyKind.latest, copies[1]),
        (CopyKind.checkpoint, copies[0]),
        (CopyKind.checkpoint, copies[2]),
      ],
    );
    final folder = BackupFolder(MemoryDrive());
    await folder.open();
    for (final c in copies) {
      await folder.add(c);
    }
    expect(await folder.latest(DeviceId.current), same(copies[1]));
    // Still found when there's nothing else.
    final only = groupCopies({
      place(PlaceKind.cloud, 'a'): [copies.first],
    });
    expect(only.single.kind, CopyKind.latest);
  });

  group('a folder on a disk', () {
    late Directory tmp;
    setUp(() async => tmp = await Directory.systemTemp.createTemp('folder'));
    tearDown(() => tmp.delete(recursive: true));

    test('holds backups like a cloud does', () async {
      final folder = BackupFolder(FolderDrive(Directory('${tmp.path}/b')));
      await folder.open();
      expect(await folder.list(), isEmpty);
      final source = File('${tmp.path}/1.pdf')..writeAsStringSync('music');
      await folder.drive.upload('files/abc', source);
      await folder.drive.write('files/def', Uint8List(3));
      await folder.add(copy(DateTime(2026, 12, 1)));
      final again = BackupFolder(FolderDrive(Directory('${tmp.path}/b')));
      await again.open();
      expect(await again.list(), hasLength(1));
      expect(again.has((path: '', hash: 'abc', size: 5)), isTrue);
      expect(again.has((path: '', hash: 'def', size: 4)), isFalse);
      final out = File('${tmp.path}/out');
      await again.drive.download('files/abc', out);
      expect(out.readAsStringSync(), 'music');
      await again.remove(await again.list());
      expect(await again.list(), isEmpty);
    });

    test('dates a file from when it’s put in', () async {
      final drive = FolderDrive(Directory('${tmp.path}/b'));
      final source = File('${tmp.path}/1.pdf')..writeAsStringSync('music');
      source.setLastModifiedSync(DateTime(2020));
      await drive.upload('files/abc', source);
      final item = (await drive.listAll()).single;
      expect(DateTime.now().difference(item.modified!).inMinutes, 0);
    });

    test('on a drive that isn’t plugged in can’t be reached', () async {
      final chosen = Directory('${tmp.path}/gone');
      final drive = FolderDrive(Directory('${chosen.path}/b'), inside: chosen);
      await expectLater(
        BackupFolder(drive).open(),
        throwsA(
          isA<DriveError>().having(
            (e) => e.problem,
            'problem',
            DriveProblem.unreachable,
          ),
        ),
      );
      expect(chosen.existsSync(), isFalse);
    });
  });
}
