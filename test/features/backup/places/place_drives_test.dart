import 'dart:io';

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
    deviceId: 'me',
    deviceName: 'Here',
    made: DateTime.utc(2026, 1, day),
    scores: 1,
    setlists: 0,
    files: const [],
  );

  final unused = BackupFolder.fileAt('0' * 40);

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
    expect(Directory('$at/backups/me').listSync(), hasLength(1));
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
