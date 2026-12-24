import 'dart:io';

import 'package:encore_sheets/core/device_id.dart';
import 'package:encore_sheets/features/backup/places/backup_folder.dart';
import 'package:encore_sheets/features/backup/places/backup_place.dart';
import 'package:encore_sheets/features/backup/places/folder_drive.dart';
import 'package:encore_sheets/features/backup/places/place_drives.dart';
import 'package:flutter_test/flutter_test.dart';

/// This device › Save to a folder of the user's, with files of their own.
void main() {
  late Directory tmp;
  setUp(() async => tmp = await Directory.systemTemp.createTemp('chosen'));
  tearDown(() => tmp.delete(recursive: true));

  File put(String path, {bool old = false}) {
    final f = File('${tmp.path}/$path')
      ..createSync(recursive: true)
      ..writeAsStringSync('x');
    if (old) f.setLastModifiedSync(DateTime(2020));
    return f;
  }

  Future<BackupFolder> open() async {
    final where = (kind: PlaceKind.device, ref: tmp.path);
    final folder = BackupFolder(await PlaceDrives.open(where), shared: false);
    await folder.open();
    return folder;
  }

  BackupCopy copy(int day) => BackupCopy(
    deviceId: DeviceId.current,
    deviceName: 'Here',
    made: DateTime.utc(2026, 1, day),
    scores: 1,
    setlists: 0,
    files: const [],
  );

  final unused = BackupFolder.fileAt('0' * 40);

  test('two names for one folder are the same place', () async {
    BackupWhere folder(String ref) => (kind: PlaceKind.folder, ref: ref);
    PlaceDrives.debugDeviceFolder = Directory('${tmp.path}/Encore Backups');
    addTearDown(() => PlaceDrives.debugDeviceFolder = null);
    final at = folder(tmp.path);
    for (final (a, b, same) in [
      (at, (kind: PlaceKind.device, ref: tmp.path), true),
      (at, folder('${tmp.path}/'), true),
      (at, folder('${tmp.path}/sub/..'), true),
      (at, folder('${tmp.path}/${BackupFolder.name}'), true),
      (at, folder(tmp.path.toUpperCase()), Platform.isWindows),
      (at, folder('${tmp.path}/sub'), false),
      (at, folder('${tmp.path}2'), false),
      (at, (kind: PlaceKind.device, ref: ''), false),
      (
        folder('${tmp.path}/Encore Backups'),
        (kind: PlaceKind.device, ref: ''),
        true,
      ),
      (at, (kind: PlaceKind.cloud, ref: 'x'), false),
    ]) {
      expect(await PlaceDrives.same(a, b), same, reason: '$a, $b');
      expect(await PlaceDrives.same(b, a), same, reason: '$b, $a');
    }
  });

  test('backups go in a folder of their own, and nothing of the user’s '
      'is deleted', () async {
    final mine = [
      put('files/taxes.pdf'),
      put('files/song.partial', old: true),
      put('movie.partial', old: true),
    ];
    final folder = await open();
    final at = '${tmp.path}/${BackupFolder.name}';
    expect(
      (await PlaceDrives.deviceFolder(tmp.path)).absolute.uri,
      Directory(at).absolute.uri,
    );
    await folder.add(copy(1));
    await folder.add(copy(2));
    await folder.remove([copy(1)]);
    expect(
      Directory('$at/backups/${DeviceId.current}').listSync(),
      hasLength(1),
    );
    expect(mine.every((f) => f.existsSync()), isTrue);
  });

  test('a folder that already holds backups goes on being used as it is, '
      'the user’s own files left alone', () async {
    final before = BackupFolder(FolderDrive(tmp), shared: false);
    await before.open();
    await before.add(copy(1));
    put(unused);
    final half = put('$unused.partial', old: true);
    final mine = [
      put('files/taxes.pdf'),
      put('files/song.partial', old: true),
      put('movie.partial', old: true),
    ];
    final folder = await open();
    expect((await PlaceDrives.deviceFolder(tmp.path)).path, tmp.path);
    expect(await folder.list(), hasLength(1));
    await folder.add(copy(2));
    await folder.remove([copy(1)]);
    expect(await folder.list(), hasLength(1));
    expect(File('${tmp.path}/$unused').existsSync(), isFalse);
    expect(half.existsSync(), isFalse);
    expect(mine.every((f) => f.existsSync()), isTrue);
  });

  test('a folder another device’s copies are in too keeps what’s new and '
      'nobody’s yet', () async {
    final folder = await open();
    BackupCopy of(String device, int day) => BackupCopy(
      deviceId: device,
      deviceName: device,
      made: DateTime.utc(2026, 1, day),
      scores: 1,
      setlists: 0,
      files: const [],
    );
    final at = '${BackupFolder.name}/$unused';
    for (final d in [1, 2, 3]) {
      await folder.add(of(DeviceId.current, d));
    }
    await folder.add(of('other', 1));
    final file = put(at);
    await folder.open();
    await folder.remove([of(DeviceId.current, 1)]);
    expect(file.existsSync(), isTrue);
    await folder.remove([of('other', 1), of(DeviceId.current, 2)]);
    expect(file.existsSync(), isFalse);
  });

  test('a copy of a backups folder on another drive is found, and its own '
      'folder there goes first', () async {
    Future<BackupFolder> onDrive() async {
      final where = (kind: PlaceKind.folder, ref: tmp.path);
      final folder = BackupFolder(await PlaceDrives.open(where));
      await folder.open();
      return folder;
    }

    final own = Directory('${tmp.path}/${BackupFolder.name}');
    final copied = BackupFolder(FolderDrive(tmp));
    await copied.open();
    await copied.add(copy(1));
    expect(await (await onDrive()).list(), hasLength(1));
    expect(own.existsSync(), isFalse);

    final beside = BackupFolder(FolderDrive(own));
    await beside.open();
    await beside.add(copy(2));
    await beside.add(copy(3));
    expect(await (await onDrive()).list(), hasLength(2));
  });

  test('a folder ending in a separator, as a drive does', () async {
    final folder = BackupFolder(
      FolderDrive(Directory('${tmp.path}${Platform.pathSeparator}')),
    );
    await folder.open();
    await folder.add(copy(1));
    put(unused);
    await folder.open();
    expect(await folder.list(), hasLength(1));
    expect(folder.has((path: '', hash: '0' * 40, size: 1)), isTrue);
  });
}
