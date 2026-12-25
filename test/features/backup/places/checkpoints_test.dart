import 'package:encore_sheets/features/backup/places/backup_folder.dart';
import 'package:encore_sheets/features/backup/places/checkpoints.dart';
import 'package:flutter_test/flutter_test.dart';

import 'memory_drive.dart';

void main() {
  late MemoryDrive drive;
  late BackupFolder folder;

  setUp(() async {
    drive = MemoryDrive();
    folder = BackupFolder(drive);
    await folder.open();
  });

  Future<void> add(
    DateTime made, {
    String device = 'a',
    int scores = 1,
    bool kept = false,
  }) => folder.add(
    BackupCopy(
      deviceId: device,
      deviceName: device,
      made: made,
      scores: scores,
      setlists: 0,
      files: const [],
      kept: kept,
    ),
  );

  Future<List<String>> days() async => [
    for (final b in await folder.list())
      b.made.toIso8601String().substring(0, 10),
  ];

  for (final (every, keep, left) in [
    (CheckpointEvery.day, 3, ['12-16', '12-15', '12-14', '12-13']),
    // Wednesday, and the Sundays before.
    (CheckpointEvery.week, 2, ['12-16', '12-13', '12-06']),
    (CheckpointEvery.month, 3, ['12-16', '11-30', '10-31', '09-30']),
    (CheckpointEvery.week, 0, ['12-16']),
  ]) {
    test('saving all day, every day: $keep of each ${every.name}', () async {
      // To Wednesday 16 December 2026.
      for (var i = 0; i <= 200; i++) {
        for (final hour in [9, 13, 20]) {
          final at = DateTime(2026, 5, 30 + i, hour);
          await add(at);
          await folder.prune('a', every: every, keep: keep, now: at);
        }
      }
      expect(await days(), [for (final d in left) '2026-$d']);
    });
  }

  test('the copy just made stays, whatever the clock said before', () async {
    await add(DateTime(2026, 12, 16, 20), scores: 1);
    for (final every in [CheckpointEvery.week, null]) {
      final now = BackupCopy(
        deviceId: 'a',
        deviceName: 'a',
        made: DateTime(2026, 12, 16, 9),
        scores: 2,
        setlists: 0,
        files: const [],
      );
      await folder.add(now);
      await folder.prune('a', every: every, keep: 0, current: now);
      expect([for (final c in await folder.list()) c.scores], [1, 2]);
    }
  });

  test('two weeks apart', () {
    final kept = Checkpoints.keep(
      [for (var i = 0; i < 100; i++) DateTime(2026, 9, 8 + i, 12)],
      every: CheckpointEvery.twoWeeks,
      keep: 3,
    ).toList()..sort((a, b) => b.compareTo(a));
    expect(kept, hasLength(4));
    for (var i = 1; i < 3; i++) {
      expect(
        DateTime.utc(kept[i].year, kept[i].month, kept[i].day)
            .difference(
              DateTime.utc(
                kept[i + 1].year,
                kept[i + 1].month,
                kept[i + 1].day,
              ),
            )
            .inDays,
        14,
      );
    }
  });

  test('copies the user kept never go', () async {
    await add(DateTime(2026, 1, 10), kept: true);
    for (var i = 1; i <= 10; i++) {
      await add(DateTime(2026, 12, i));
      await folder.prune('a', every: CheckpointEvery.week, keep: 0);
    }
    expect(await days(), ['2026-12-10', '2026-01-10']);
  });

  test('after a long break, the copies from before it stay', () async {
    await add(DateTime(2026, 1, 10), scores: 16);
    for (var i = 1; i <= 10; i++) {
      final day = DateTime(2026, 12, i);
      await add(day, scores: 0);
      await folder.prune('a', every: CheckpointEvery.month, keep: 1, now: day);
    }
    expect((await folder.list()).last.scores, 16);
  });

  test('files another device’s copy names since stay', () async {
    final file = (path: 'scores/1.pdf', hash: 'a' * 40, size: 1);
    BackupCopy copy(String device, int day, List<BackupFile> files) =>
        BackupCopy(
          deviceId: device,
          deviceName: device,
          made: DateTime(2026, 12, day),
          scores: 1,
          setlists: 0,
          files: files,
        );
    final at = BackupFolder.fileAt(file.hash);
    drive.put(at, 'x', DateTime(2020));
    await folder.open();
    await folder.add(copy('a', 1, [file]));
    await folder.add(copy('a', 2, const []));
    // It has the file already, so it only adds its copy.
    final other = BackupFolder(drive);
    await other.open();
    final theirs = copy('b', 3, [file]);
    await other.add(theirs);
    await folder.prune('a', every: null, keep: 0);
    expect(drive.files, contains(at));
    await other.remove([theirs]);
    expect(drive.files, isNot(contains(at)));
  });

  test('a copy and its files go, also when they are there twice', () async {
    final file = (path: 'scores/1.pdf', hash: 'a' * 40, size: 1);
    drive.put(BackupFolder.fileAt(file.hash), 'x', DateTime(2020));
    final copy = BackupCopy(
      deviceId: 'a',
      deviceName: 'a',
      made: DateTime(2026, 12),
      scores: 1,
      setlists: 0,
      files: [file],
    );
    await folder.open();
    await folder.add(copy);
    drive.twins.addAll(drive.files.keys);
    await folder.remove([copy]);
    expect(drive.files, isEmpty);
  });

  test('leaves other devices, and names it can’t read, alone', () async {
    const odd = [
      'backups/a/2020.json',
      'backups/a/2026-12-01T02-10-00-000Z (1).json',
      'backups/a/2026-13-45T02-10-00-000Z.json',
    ];
    for (final p in odd) {
      drive.put(p, 'x', DateTime(2020));
    }
    drive.put(BackupFolder.fileAt('0' * 40), 'x', DateTime(2020));
    await folder.open();
    for (var h = 0; h < 6; h++) {
      await add(DateTime(2026, 12, 16, h), device: 'b');
      await add(DateTime(2026, 12, 16, h));
    }
    await folder.prune('a', every: CheckpointEvery.day, keep: 1);
    expect(drive.files.keys, containsAll(odd));
    // They can't be read, so the files may be theirs.
    expect(drive.files, contains(BackupFolder.fileAt('0' * 40)));
    int of(String device) => drive.files.keys
        .where((p) => BackupFolder.nameOf(p) != null)
        .where((p) => p.startsWith('backups/$device/'))
        .length;
    expect(of('a'), 1);
    expect(of('b'), 6);
  });

  test('reads when a backup was made from its name', () {
    for (final t in [
      DateTime.utc(2026, 12, 16, 2, 10, 5, 7),
      DateTime.utc(2026, 12, 16, 2, 10, 5, 7, 89),
      DateTime(2026, 7, 1, 23, 59),
    ]) {
      for (final kept in [false, true]) {
        final name = BackupFolder.nameOf(
          BackupFolder.copyAt('a', t, kept: kept),
        )!;
        expect(name.made.isAtSameMomentAs(t), isTrue);
        expect(name.kept, kept);
      }
    }
  });
}
