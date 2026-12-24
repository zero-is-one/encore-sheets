import 'dart:io';

import 'package:encore_sheets/core/library/library.dart';
import 'package:encore_sheets/core/models/score.dart';
import 'package:encore_sheets/core/storage/app_storage.dart';
import 'package:encore_sheets/features/backup/places/backup_places.dart';
import 'package:encore_sheets/features/backup/places/place_drives.dart';
import 'package:encore_sheets/features/reader/practice/audio_library.dart';
import 'package:encore_sheets/features/storage/storage_use.dart';
import 'package:encore_sheets/features/storage/widgets/storage_page.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/localized_app.dart';

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);
  late Directory tmp;

  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('storage_use');
    await AppStorage.init(dir: tmp);
    await Library.load();
    PlaceDrives.debugDeviceFolder = Directory('${tmp.path}/backups');
    StorageUse.debugCache = Directory('${tmp.path}/cache');
    BackupPlaces.shared = BackupPlaces();
  });

  tearDown(() async {
    PlaceDrives.debugDeviceFolder = null;
    StorageUse.debugCache = null;
    BackupPlaces.shared = BackupPlaces();
    await Library.close();
    AppStorage.reset();
    await tmp.delete(recursive: true);
  });

  /// Makes a file of [size] bytes at [path], from the app's folder.
  File put(String path, int size) => File('${tmp.path}/$path')
    ..createSync(recursive: true)
    ..writeAsBytesSync(List.filled(size, 0));

  void score(int id, int size) {
    put('library/scores/$id.pdf', size);
    Library.shared.add(
      Score(id: id, title: 'Score $id', composer: '', file: 'scores/$id.pdf'),
    );
  }

  test('counts every file once, under its kind', () async {
    score(901, 1000);
    score(902, 2000);
    Library.shared.trashScores([902]);
    put('library/audio/library/a.mp3', 300);
    put('library/audio/901/take_1.m4a', 40);
    put('earlier-versions/1.pdf', 500);
    put('backups/files/h1', 70);
    put('backups/my own.txt', 9999);
    put('snapshots/1_2_Daily.zip', 7);
    put('library/thumbs/901-1.png', 20);
    put('cache/encore_1.wav', 5);

    final use = await StorageUse.measure();
    expect(use.scores, {'scores/901.pdf': 1000});
    expect(use.of(StorageKind.scores), greaterThanOrEqualTo(1000));
    expect(use.audio, {'audio/library/a.mp3': 300, 'audio/901/take_1.m4a': 40});
    expect(use.of(StorageKind.audio), 340);
    expect(use.of(StorageKind.trash), 2500);
    expect(use.of(StorageKind.backups), 77);
    expect(use.of(StorageKind.cache), 25);
    expect(use.total, StorageKind.values.fold(0, (sum, k) => sum + use.of(k)));
  });

  test('clearing leaves the scores, and what other apps keep', () async {
    score(901, 1000);
    final sound = put('cache/encore_1.wav', 5);
    final thumb = put('library/thumbs/901-1.png', 20);
    final other = put('cache/other-app.txt', 5);
    await StorageUse.clearCache();
    expect(sound.existsSync(), isFalse);
    expect(thumb.existsSync(), isFalse);
    expect(other.existsSync(), Platform.isWindows || Platform.isLinux);
    expect(AppStorage.file('scores/901.pdf').existsSync(), isTrue);
  });

  testWidgets('Audio deletes what is on no score, with Undo', (
    tester,
  ) async {
    // As narrow as the card gets.
    tester.view.physicalSize = const Size(320, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    Future<void> settle() async {
      for (var i = 0; i < 15; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 40)),
        );
        await tester.pump(const Duration(milliseconds: 40));
      }
    }

    final audio = AudioLibrary.shared;
    late final LibraryAudio spare;
    await tester.runAsync(() async {
      score(901, 1000);
      for (final (name, scores) in [
        ('Used', {901}),
        ('Spare', <int>{}),
      ]) {
        put('library/audio/library/$name.mp3', 2048);
        final a = audio.adopt(
          name: name,
          file: 'audio/library/$name.mp3',
          length: Duration.zero,
          scores: scores,
        );
        if (name == 'Spare') spare = a;
      }
    });
    await tester.pumpWidget(
      const LocalizedApp(
        home: Scaffold(body: SingleChildScrollView(child: StoragePage())),
      ),
    );
    expect(find.text('…'), findsWidgets);
    await settle();
    expect(find.text('4 KB'), findsOneWidget);

    await tester.tap(find.text('Audio'));
    await tester.pump();
    expect(find.text('1 audio file isn’t on any score · 2 KB'), findsOneWidget);
    expect(find.text('Spare'), findsOneWidget);
    expect(find.text('Used'), findsNothing);

    await tester.tap(find.text('Delete it'));
    await settle();
    expect(audio.items.single.name, 'Used');
    expect(find.text('Every audio file is on a score.'), findsOneWidget);
    expect(find.text('Audio file deleted'), findsOneWidget);

    await tester.tap(find.text('Undo'));
    await settle();
    expect(audio.items, hasLength(2));
    expect(File(spare.path!).existsSync(), isTrue);
    expect(find.text('Delete it'), findsOneWidget);

    // Every kind opens without overflowing.
    for (final kind in ['Scores', 'Backups here', 'Trash', 'Cache']) {
      await tester.tap(find.text(kind));
      await tester.pump();
    }
    expect(find.text('Clear'), findsOneWidget);
    // The timers of the toast and the deletion, and of saving.
    await tester.pump(const Duration(seconds: 10));
    await settle();
  });
}
