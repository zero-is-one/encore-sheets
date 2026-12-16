import 'package:encore_sheets/features/backup/cloud/cloud_backup_folder.dart';
import 'package:encore_sheets/features/backup/cloud/cloud_backup_retention.dart';
import 'package:flutter_test/flutter_test.dart';

import 'memory_drive.dart';

void main() {
  late MemoryDrive drive;
  late CloudBackupFolder folder;

  setUp(() async {
    drive = MemoryDrive();
    folder = CloudBackupFolder(drive);
    await folder.open();
  });

  Future<void> add(DateTime made, {String device = 'a', int scores = 1}) =>
      folder.add(
        CloudBackupInfo(
          deviceId: device,
          deviceName: device,
          made: made,
          scores: scores,
          setlists: 0,
          files: const [],
        ),
      );

  Future<List<String>> days() async => [
    for (final b in await folder.list())
      b.made.toUtc().toIso8601String().substring(0, 10),
  ];

  test('daily backups over several months thin out', () async {
    // To Wednesday 16 December 2026.
    for (var i = 0; i <= 300; i++) {
      final day = DateTime.utc(2026, 2, 19 + i, 2, 10);
      await add(day);
      await folder.prune('a', now: day);
      expect(drive.files.length, lessThanOrEqualTo(CloudBackupRetention.most));
    }
    expect(await days(), [
      // The newest three.
      '2026-12-16', '2026-12-15', '2026-12-14',
      // The Sundays of the four weeks before, with November's last on the
      // Monday after one.
      '2026-12-13', '2026-12-06', '2026-11-30', '2026-11-29', '2026-11-22',
      // The last of the months before.
      '2026-10-31', '2026-09-30', '2026-08-31', '2026-07-31', '2026-06-30',
    ]);
    expect(CloudBackupRetention.most, 13);
  });

  test('after a long break, the copies from before it stay', () async {
    await add(DateTime.utc(2026, 1, 10), scores: 16);
    for (var i = 1; i <= 10; i++) {
      final day = DateTime.utc(2026, 12, i);
      await add(day, scores: 0);
      await folder.prune('a', now: day);
    }
    expect((await folder.list()).last.scores, 16);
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
    drive.put('files/old', 'x', DateTime(2020));
    await folder.open();
    for (var h = 0; h < 6; h++) {
      await add(DateTime.utc(2026, 12, 16, h), device: 'b');
      await add(DateTime.utc(2026, 12, 16, h));
    }
    await folder.prune('a');
    expect(drive.files.keys, containsAll(odd));
    // They can't be read, so the files may be theirs.
    expect(drive.files, contains('files/old'));
    int of(String device) => drive.files.keys
        .where((p) => CloudBackupFolder.madeAt(p) != null)
        .where((p) => p.startsWith('backups/$device/'))
        .length;
    expect(of('a'), 3);
    expect(of('b'), 6);
  });

  test('reads when a backup was made from its name', () {
    for (final t in [
      DateTime.utc(2026, 12, 16, 2, 10, 5, 7),
      DateTime.utc(2026, 12, 16, 2, 10, 5, 7, 89),
      DateTime(2026, 7, 1, 23, 59),
    ]) {
      final at = CloudBackupFolder.backupAt('a', t);
      expect(CloudBackupFolder.madeAt(at)!.isAtSameMomentAs(t), isTrue);
    }
  });
}
