import 'dart:convert';
import 'dart:io';

import 'package:encore_sheets/core/library/library.dart';
import 'package:encore_sheets/core/storage/app_storage.dart';
import 'package:encore_sheets/core/storage/auto_backup.dart';
import 'package:encore_sheets/core/storage/backup.dart';
import 'package:encore_sheets/core/storage/backup_space.dart';
import 'package:encore_sheets/core/storage/disk_space.dart';
import 'package:encore_sheets/core/storage/save_trouble.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late Directory tmp;
  late Directory folder;
  final auto = AutoBackup.shared;

  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('encore_space');
    folder = Directory('${tmp.path}/backups')..createSync();
    await AppStorage.init(dir: tmp);
    await Library.load();
    await Library.replaceWith(Library.sample());
    BackupSpace.spare = 1000;
    auto
      ..reset()
      ..folderPath = folder.path;
  });

  tearDown(() async {
    auto.reset();
    await Library.close();
    AppStorage.reset();
    DiskSpace.fake = null;
    BackupSpace.spare = 200 * 1024 * 1024;
    await tmp.delete(recursive: true);
  });

  /// A backup in the folder, made in January 2026 on [day].
  Future<File> put(int day, {bool automatic = true, bool good = true}) async {
    final t = DateTime(2026, 1, day);
    final f = File(
      '${folder.path}/${AutoBackup.fileName(t, automatic: automatic)}',
    );
    if (good) {
      await Backups.writeFull(f);
    } else {
      f.writeAsStringSync('cut short');
    }
    f.setLastModifiedSync(t);
    return f;
  }

  Future<int> needs() async => (await BackupSpace.needed())!;
  Future<int> count({bool automatic = true}) async =>
      (await auto.list()).where((b) => b.automatic == automatic).length;

  test('with room, the newest three stay', () async {
    for (var i = 1; i <= 3; i++) {
      await put(i);
    }
    DiskSpace.fake = (_) => 1 << 50;
    await auto.runIfDue();
    expect(auto.error, isNull);
    expect(await count(), 3);
    expect(auto.short, isFalse);
    expect(auto.lastAutomatic, isNotNull);
  });

  test('when the free space cannot be read, nothing changes', () async {
    for (var i = 1; i <= 3; i++) {
      await put(i);
    }
    DiskSpace.fake = (_) => null;
    await auto.runIfDue();
    expect(await count(), 3);
    expect(auto.noRoom, isNull);
    expect(auto.lastAutomatic, isNotNull);
  });

  test('short of room, one automatic backup is kept, and the ones made by '
      'hand all stay', () async {
    for (var i = 1; i <= 3; i++) {
      await put(i);
    }
    await put(4, automatic: false);
    await put(5, automatic: false);
    final enough = await needs();
    // Deleting the older ones makes the room.
    DiskSpace.fake = (_) =>
        folder.listSync().length > 3 ? enough - 1 : enough + 1;
    await auto.runIfDue();
    expect(auto.error, isNull);
    expect(auto.noRoom, isNull);
    expect(auto.short, isTrue);
    expect(await count(), 1);
    expect(await count(automatic: false), 2);
    expect(auto.lastAutomatic, isNotNull);
  });

  test('when it still does not fit it is skipped, the newest kept, and '
      'made once there is room', () async {
    for (var i = 1; i <= 3; i++) {
      await put(i);
    }
    DiskSpace.fake = (_) => 500;
    await auto.runIfDue();
    expect(auto.error, isNull);
    expect(auto.noRoom?.free, 500);
    expect(auto.noRoom?.kept, isTrue);
    expect(auto.lastAutomatic, isNull);
    final left = await auto.list();
    expect(left.single.made, DateTime(2026, 1, 3));
    // Again and again, never the only one.
    await auto.runIfDue();
    expect(await count(), 1);

    DiskSpace.fake = (_) => 1 << 50;
    await auto.runIfDue();
    expect(auto.noRoom, isNull);
    expect(await count(), 2);
  });

  test('a damaged newest backup never costs the last good one', () async {
    await put(1);
    final good = await put(2);
    await put(3, good: false);
    DiskSpace.fake = (_) => 500;
    await auto.runIfDue();
    expect(good.existsSync(), isTrue);
    expect(await count(), 2);
  });

  test('with no good one among them, none are deleted', () async {
    for (var i = 1; i <= 3; i++) {
      await put(i, good: false);
    }
    DiskSpace.fake = (_) => 500;
    await auto.runIfDue();
    expect(await count(), 3);
  });

  test('no backup is made of changes that are not saved', () async {
    DiskSpace.fake = (_) => 1 << 50;
    SaveTrouble.shared.failed('x', 'test', StateError('x'), null, () async {});
    await auto.runIfDue();
    expect(await auto.list(), isEmpty);
    SaveTrouble.shared.saved('x');
    await auto.runIfDue();
    expect(await auto.list(), hasLength(1));
  });

  test('one left half-written a while ago is cleared away', () async {
    final name = AutoBackup.fileName(DateTime(2026), automatic: true);
    final old = File('${folder.path}/$name.partial')
      ..writeAsStringSync('half')
      ..setLastModifiedSync(DateTime(2026));
    final now = File('${folder.path}/x$name.partial')..writeAsStringSync('h');
    DiskSpace.fake = (_) => 1 << 50;
    await auto.runIfDue();
    expect(old.existsSync(), isFalse);
    expect(now.existsSync(), isTrue);
  });

  test('its settings outlive a file that cannot be written', () async {
    final inTheWay = Directory('${tmp.path}/backups.json.tmp')..createSync();
    auto.keep = 7;
    expect(SaveTrouble.shared.unsaved, isTrue);
    inTheWay.deleteSync();
    await SaveTrouble.shared.retryNow();
    final saved = File('${tmp.path}/backups.json').readAsStringSync();
    expect((jsonDecode(saved) as Map)['keep'], 7);
  });
}
