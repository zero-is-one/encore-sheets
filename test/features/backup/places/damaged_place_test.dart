import 'dart:io';

import 'package:encore_sheets/core/library/library.dart';
import 'package:encore_sheets/core/models/score.dart';
import 'package:encore_sheets/core/storage/app_storage.dart';
import 'package:encore_sheets/core/storage/library_recovery.dart';
import 'package:encore_sheets/features/backup/places/backup_folder.dart';
import 'package:encore_sheets/features/backup/places/backup_places.dart';
import 'package:encore_sheets/features/backup/places/copy_zip.dart';
import 'package:encore_sheets/features/backup/places/library_pack.dart';
import 'package:encore_sheets/features/backup/places/library_restore.dart';
import 'package:encore_sheets/features/backup/places/place_drives.dart';
import 'package:flutter_test/flutter_test.dart';

/// Files that went bad in a backup folder on a disk, their sizes the same.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tmp;
  late Directory folder;
  late BackupPlaces places;
  const device = (kind: PlaceKind.device, ref: '');
  const pdf = 'scores/1.pdf';
  const audio = 'audio/1/1.m4a';

  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('encore_damaged_place');
    folder = Directory('${tmp.path}/backups');
    PlaceDrives.debugDeviceFolder = folder;
    await AppStorage.init(dir: tmp);
    await Library.load();
    Library.shared.add(const Score(id: 1, title: 'One', file: pdf));
    for (final path in [pdf, audio]) {
      AppStorage.file(path)
        ..createSync(recursive: true)
        ..writeAsStringSync('good $path');
    }
    places = BackupPlaces.shared = BackupPlaces();
    expect(await places.save('device'), isTrue);
  });

  tearDown(() async {
    places.stop();
    await places.settled();
    BackupPlaces.shared = BackupPlaces();
    LibraryRecovery.backups = null;
    PlaceDrives.debugDeviceFolder = null;
    await Library.close();
    AppStorage.reset();
    Library.shared = Library.sample();
    for (var i = 0; tmp.existsSync() && i < 20; i++) {
      try {
        await tmp.delete(recursive: true);
      } on FileSystemException {
        await Future<void>.delayed(const Duration(milliseconds: 50));
      }
    }
  });

  Future<BackupCopy> copy() async =>
      (await (await places.openFolder(device)).list()).single;

  /// Changes a byte of what the backup has of [path]; back again when it's
  /// done twice.
  Future<void> damage(String path) async {
    final f = (await copy()).files.singleWhere((f) => f.path == path);
    final at = File('${folder.path}/${BackupFolder.fileAt(f.hash)}');
    final bytes = at.readAsBytesSync();
    bytes[bytes.length - 1] ^= 1;
    at.writeAsBytesSync(bytes);
  }

  test('go into no backup file made to be merged', () async {
    final out = File('${tmp.path}/out.zip');
    Future<void> zip() async =>
        zipCopy(await places.openFolder(device), await copy(), out);
    // Those the library here has itself aren't taken from there.
    for (final path in [pdf, audio]) {
      AppStorage.file(path).writeAsStringSync('mine $path');
    }
    await zip();
    for (final path in [pdf, audio, LibraryPack.path]) {
      if (out.existsSync()) out.deleteSync();
      await damage(path);
      await expectLater(zip(), throwsA(isA<BackupFileLost>()), reason: path);
      expect(out.existsSync(), isFalse, reason: path);
      await damage(path);
    }
    await zip();
  });

  test('replace nothing in a restore', () async {
    await damage(pdf);
    AppStorage.file(pdf).writeAsStringSync('mine');
    final restore = LibraryRestore(places: places);
    addTearDown(restore.reset);
    await restore.start(device, await copy());
    await restore.resume();
    for (var i = 0; i < 200 && restore.active; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
    expect(restore.firstMissing, pdf);
    final now = AppStorage.file(pdf);
    expect(now.existsSync() ? now.readAsStringSync() : 'mine', 'mine');
  });

  Future<Recovered> recover() async {
    LibraryRecovery.backups = recoveryCopies;
    await AppStorage.flush();
    await Library.close();
    AppStorage.closeDatabase();
    AppStorage.file('library.db').writeAsStringSync('damaged' * 2000);
    expect(await LibraryRecovery.open(dir: tmp), isNotNull);
    final from = (await LibraryRecovery.copies()).single;
    return LibraryRecovery.restore(
      await from.open(),
      nameFor: (id) => '$id',
      of: from,
    );
  }

  for (final here in [true, false]) {
    test('are left out of a recovery, which brings back the rest'
        '${here ? '' : ', though they’re gone here'}', () async {
      await damage(pdf);
      await damage(audio);
      if (!here) {
        AppStorage.file(pdf).deleteSync();
        AppStorage.file(audio).deleteSync();
      }
      await recover();
      expect(Library.shared.scores.single.title, 'One');
      for (final path in [pdf, audio]) {
        final f = AppStorage.file(path);
        expect(f.existsSync(), here);
        if (here) expect(f.readAsStringSync(), 'good $path');
      }
    });
  }

  test('a copy whose library went bad is damaged', () async {
    await damage(LibraryPack.path);
    await expectLater(recover(), throwsA(isA<DamagedCopy>()));
  });
}
