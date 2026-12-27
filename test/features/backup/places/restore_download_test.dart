import 'dart:async';
import 'dart:io';

import 'package:encore_sheets/core/library/library.dart';
import 'package:encore_sheets/core/models/score.dart';
import 'package:encore_sheets/core/storage/app_storage.dart';
import 'package:encore_sheets/core/storage/library_lock.dart';
import 'package:encore_sheets/core/storage/pending_files.dart';
import 'package:encore_sheets/core/storage/secret_store.dart';
import 'package:encore_sheets/core/unsaved_work.dart';
import 'package:encore_sheets/features/backup/places/backup_folder.dart';
import 'package:encore_sheets/features/backup/places/backup_places.dart';
import 'package:encore_sheets/features/backup/places/folder_drive.dart';
import 'package:encore_sheets/features/backup/places/library_restore.dart';
import 'package:encore_sheets/features/backup/widgets/backup_notice.dart';
import 'package:encore_sheets/features/import/cloud/cloud_accounts.dart';
import 'package:encore_sheets/features/import/cloud/cloud_service.dart';
import 'package:encore_sheets/features/reader/marks/score_marks.dart';
import 'package:encore_sheets/features/reader/practice/audio_library.dart';
import 'package:encore_sheets/features/sync/cloud/sync_drive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../../../helpers/localized_app.dart';
import 'memory_drive.dart';

/// Holds the PDFs' files open part way, as a big one is for long, until
/// [go] completes.
class _SlowDrive extends MemoryDrive {
  Completer<void>? go;
  bool open = false;
  int downloads = 0;

  @override
  Future<void> download(String path, File dest) async {
    downloads++;
    if (go case final go? when files[path]!.bytes.length == 3) {
      final f = await dest.open(mode: FileMode.write);
      open = true;
      await go.future;
      await f.close();
    }
    await super.download(path, dest);
  }
}

/// The files of a restore, which come after its library is in place: what
/// may keep them from coming.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tmp;
  late CloudAccount account;
  late BackupWhere cloud;
  late _SlowDrive drive;

  /// What other accounts than [account] open.
  late SyncDrive other;

  /// What an account of its own opens, by the account's id.
  final drives = <String, SyncDrive>{};
  late BackupPlaces backup;
  late LibraryRestore restore;
  late BackupCopy copy;

  File pdf(int id) => AppStorage.file('scores/$id.pdf');

  Future<void> removePdfs() async {
    for (final id in [1, 2]) {
      if (pdf(id).existsSync()) await pdf(id).delete();
    }
  }

  /// Scores 1 and 2, backed up; then their PDFs are gone from here.
  setUp(() async {
    GoogleFonts.config.allowRuntimeFetching = false;
    tmp = await Directory.systemTemp.createTemp('encore_restore_download');
    SecretStore.fake = {};
    await AppStorage.init(dir: tmp);
    await Library.load();
    await Library.replaceWith(Library.fromJson({'scores': <Object?>[]}));
    for (final (id, music) in [(1, 'one'), (2, 'two')]) {
      Library.shared.add(
        Score(id: id, title: music, composer: '', file: 'scores/$id.pdf'),
      );
      await pdf(id).parent.create(recursive: true);
      await pdf(id).writeAsString(music);
    }
    account = await CloudAccounts.shared.add(
      service: CloudService.webDav,
      name: 'me',
    );
    cloud = (kind: PlaceKind.cloud, ref: account.id);
    drive = _SlowDrive();
    other = MemoryDrive();
    backup = BackupPlaces(
      open: (w) async {
        if (w.kind == PlaceKind.device) return MemoryDrive();
        if (w.kind == PlaceKind.cloud && BackupPlaces.accountOf(w) == null) {
          throw const DriveError(DriveProblem.auth);
        }
        return w == cloud ? drive : drives[w.ref] ?? other;
      },
      metered: () async => false,
    );
    final id = backup.add(cloud).id;
    backup.stop();
    expect(await backup.save(id), isTrue);
    copy = (await (await backup.openFolder(cloud)).list()).first;
    await removePdfs();
    restore = LibraryRestore(places: backup);
  });

  tearDown(() async {
    backup.stop();
    await backup.settled();
    restore.reset();
    LibraryRestore.shared = LibraryRestore();
    for (final a in [...CloudAccounts.shared.all]) {
      await CloudAccounts.shared.remove(a);
    }
    await Library.close();
    AppStorage.reset();
    SecretStore.fake = null;
    await tmp.delete(recursive: true);
  });

  test('a practice note being typed goes with the replaced library', () async {
    addTearDown(() {
      ScoreMarks.forget(1);
      UnsavedWork.savers.clear();
      UnsavedWork.closers.clear();
    });
    final typed = ScoreMarks.of(1)..noteDraft = 'Not added yet';
    await restore.start(cloud, copy);
    expect(typed.notes.single.text, 'Not added yet');
    typed.noteDraft = 'Typed since';
    await UnsavedWork.saveAll();
    expect(AppStorage.read('marks/1')?['notes'], isNull);
    for (var i = 0; i < 300 && restore.active; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
  });

  Future<void> until(bool Function() f) async {
    for (var i = 0; i < 300 && !f(); i++) {
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
    expect(f(), isTrue);
  }

  /// The restore's library is here, but its account is gone, and its files
  /// with it; the place is backed up to a new account.
  Future<void> otherAccount() async {
    drive.hold = true;
    await restore.start(cloud, copy);
    drive.error = const DriveError(DriveProblem.auth);
    drive.release();
    await until(() => restore.error != null);
    await CloudAccounts.shared.remove(account);
    final again = await CloudAccounts.shared.add(
      service: CloudService.webDav,
      name: 'me again',
    );
    final place = backup.places.firstWhere((p) => p.where == cloud);
    backup.move(place.id, (kind: PlaceKind.cloud, ref: again.id));
  }

  test('its account connected again: the files come from there', () async {
    await otherAccount();
    (other as MemoryDrive).files.addAll(drive.files);
    await restore.resume();
    expect(restore.active, isFalse);
    expect(pdf(1).readAsStringSync(), 'one');
    expect(pdf(2).readAsStringSync(), 'two');
  });

  test('another account without the backup doesn’t count the files as '
      'missing; giving up on them lets the library be backed up', () async {
    await otherAccount();
    await restore.resume();
    expect(restore.incomplete, isFalse);
    expect(restore.error, isA<DriveError>());
    expect(PendingFiles.shared.isNotEmpty, isTrue);
    restore.giveUp();
    expect(restore.active, isFalse);
    expect(restore.reads(backup.places.first.where), isFalse);
    expect(PendingFiles.shared.isEmpty, isTrue);
    expect(File('${tmp.path}/backup-restore.json').existsSync(), isFalse);
    expect(await backup.save(backup.places.first.id), isTrue);
  });

  test('another restore begun while a PDF downloads waits for it', () async {
    final go = drive.go = Completer();
    await restore.start(cloud, copy);
    await until(() => drive.open);
    final before = drive.downloads;
    final second = restore.start(cloud, copy);
    await Future<void>.delayed(const Duration(milliseconds: 300));
    expect(drive.downloads, before);
    expect(restore.starting, isTrue);
    go.complete();
    await second;
    await until(() => !restore.active);
    expect(pdf(1).readAsStringSync(), 'one');
    expect(pdf(2).readAsStringSync(), 'two');
  });

  test('the list of what is left can’t be written: the files still come, and '
      'the library can be backed up', () async {
    final go = drive.go = Completer();
    await restore.start(cloud, copy);
    await until(() => drive.open);
    final list = File('${tmp.path}/backup-restore.json');
    // As a virus scanner does (Windows neither replaces nor deletes it).
    final held = list.openSync();
    go.complete();
    await until(() => !restore.active);
    expect(restore.error, isNull);
    expect(pdf(1).readAsStringSync(), 'one');
    expect(pdf(2).readAsStringSync(), 'two');
    expect(PendingFiles.shared.isEmpty, isTrue);
    expect(await backup.save(backup.places.first.id), isTrue);
    held.closeSync();
    await restore.resume();
    expect(list.existsSync(), isFalse);
  });

  test('the PDF of a score erased meanwhile doesn’t come, one in the Trash '
      'does', () async {
    void erase(int id) => Library.shared
      ..trashScores([id])
      ..emptyTrash();
    final go = drive.go = Completer();
    await restore.start(cloud, copy);
    // One on its way, and one still to come.
    await until(() => drive.open);
    [1, 2].forEach(erase);
    go.complete();
    await until(() => !restore.active);
    expect(restore.incomplete, isFalse);
    expect(PendingFiles.shared.isEmpty, isTrue);
    expect(pdf(1).parent.listSync(), isEmpty);

    drive
      ..go = null
      ..hold = true;
    await restore.start(cloud, copy);
    Library.shared.trashScores([1]);
    drive.release();
    await until(() => !restore.active);
    expect(pdf(1).readAsStringSync(), 'one');
    expect(pdf(2).readAsStringSync(), 'two');
  });

  test('the recordings of a score erased meanwhile don’t come, but one in '
      'the audio library does', () async {
    File audio(int id) => AppStorage.file('audio/$id/take_1.m4a');
    for (final id in [1, 2]) {
      await audio(id).parent.create(recursive: true);
      await audio(id).writeAsString('take $id');
      await pdf(id).writeAsString('pdf $id');
    }
    final saved = AppStorage.file('audio/1/take_2.m4a');
    await saved.writeAsString('saved');
    AudioLibrary.shared.adopt(
      name: 'Saved',
      file: 'audio/1/take_2.m4a',
      length: Duration.zero,
    );
    await AppStorage.flush();
    expect(await backup.save(backup.places.first.id), isTrue);
    copy = (await (await backup.openFolder(cloud)).list()).first;
    await removePdfs();
    for (final f in [audio(1), audio(2), saved]) {
      await f.delete();
    }

    drive.hold = true;
    await restore.start(cloud, copy);
    Library.shared
      ..trashScores([1])
      ..emptyTrash()
      ..trashScores([2]);
    drive.release();
    await until(() => !restore.active);
    expect(audio(1).existsSync(), isFalse);
    expect(audio(2).readAsStringSync(), 'take 2');
    expect(saved.readAsStringSync(), 'saved');
  });

  test('a drive unplugged part way: the rest comes once it’s back', () async {
    final usb = Directory('${tmp.path}/usb');
    final away = Directory('${tmp.path}/unplugged');
    other = FolderDrive(Directory('${usb.path}/Backup'), inside: usb);
    for (final MapEntry(key: path, value: f) in drive.files.entries) {
      final file = File('${usb.path}/Backup/$path');
      await file.parent.create(recursive: true);
      await file.writeAsBytes(f.bytes);
    }
    void unplug() {
      if (restore.doneFiles == 1 && usb.existsSync()) {
        usb.renameSync(away.path);
      }
    }

    restore.addListener(unplug);
    await restore.start((kind: PlaceKind.folder, ref: usb.path), copy);
    await until(() => away.existsSync() && !restore.downloading);
    restore.removeListener(unplug);
    expect(restore.lost, 0);
    expect(restore.error, isA<DriveError>());
    away.renameSync(usb.path);
    await restore.resume();
    expect(restore.incomplete, isFalse);
    expect(pdf(1).readAsStringSync(), 'one');
    expect(pdf(2).readAsStringSync(), 'two');
  });

  testWidgets('a place with only some of the files gives those; Try again gets '
      'the rest once the right account is back', (tester) async {
    var opened = 0;
    await tester.runAsync(() async {
      await otherAccount();
      final two = BackupFolder.fileAt(
        copy.files.firstWhere((f) => f.path == 'scores/2.pdf').hash,
      );
      (other as MemoryDrive).files[two] = drive.files[two]!;
      await restore.resume();
    });
    expect(pdf(2).readAsStringSync(), 'two');
    expect(pdf(1).existsSync(), isFalse);
    expect(restore.incomplete, isFalse);
    expect(restore.lost, 0);
    expect(restore.error, isA<DriveError>());
    // It may still need what's in any of them, also when only it knows.
    final again = backup.places.last.where;
    expect(restore.reads(again), isTrue);
    expect(LibraryRestore(places: backup).reads(again), isTrue);
    File('${tmp.path}/backup-restore.json').deleteSync();
    expect(restore.reads(again), isTrue);

    LibraryRestore.shared = restore;
    await tester.pumpWidget(
      LocalizedApp(
        home: Scaffold(body: BackupNotice(onSetUp: () => opened++)),
      ),
    );
    Future<void> tryAgain() async {
      await tester.runAsync(() async {
        await tester.tap(find.text('Try again'));
        await until(() => !restore.downloading);
        await Future<void>.delayed(const Duration(milliseconds: 20));
      });
      await tester.pump();
    }

    await tryAgain();
    expect(opened, 1);
    await tester.runAsync(() async {
      final right = await CloudAccounts.shared.add(
        service: CloudService.webDav,
        name: 'the right one',
      );
      drives[right.id] = MemoryDrive()..files.addAll(drive.files);
      backup
        ..add((kind: PlaceKind.cloud, ref: right.id))
        ..stop();
    });
    await tester.pump();
    await tryAgain();
    expect(opened, 1);
    expect(restore.active, isFalse);
    expect(restore.incomplete, isFalse);
    expect(pdf(1).readAsStringSync(), 'one');
  });

  testWidgets('a stopped download can be given up, after a question', (
    tester,
  ) async {
    await tester.runAsync(otherAccount);
    LibraryRestore.shared = restore;
    await tester.pumpWidget(
      LocalizedApp(
        home: Scaffold(body: BackupNotice(onSetUp: () {})),
      ),
    );
    await tester.tap(find.text('Stop downloading'));
    await tester.pump();
    expect(restore.active, isTrue);
    await tester.tap(find.text('Stop downloading'));
    await tester.pump();
    expect(restore.active, isFalse);
    expect(find.text('Restoring your library'), findsNothing);
  });

  test('a PDF a sync still changes is not one to keep', () async {
    await pdf(1).writeAsString('one');
    final go = Completer<void>();
    final sync = LibraryLock.run(() async {
      await go.future;
      // As long as the one in the backup.
      await pdf(1).writeAsString('NEW');
    });
    final done = restore.start(cloud, copy);
    await Future<void>.delayed(const Duration(milliseconds: 300));
    go.complete();
    await sync;
    await done;
    await until(() => !restore.active);
    expect(await pdf(1).readAsString(), 'one');
  });
}
