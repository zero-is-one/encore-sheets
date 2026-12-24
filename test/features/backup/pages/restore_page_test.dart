import 'dart:io';

import 'package:clock/clock.dart';
import 'package:encore_sheets/core/library/library.dart';
import 'package:encore_sheets/core/models/score.dart';
import 'package:encore_sheets/core/storage/app_storage.dart';
import 'package:encore_sheets/features/backup/backup_nav.dart';
import 'package:encore_sheets/features/backup/pages/restore_page.dart';
import 'package:encore_sheets/features/backup/places/backup_places.dart';
import 'package:encore_sheets/features/backup/places/copy_groups.dart';
import 'package:encore_sheets/features/backup/places/library_restore.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../../../helpers/localized_app.dart';
import '../places/memory_drive.dart';

/// What the page asks of the card.
class _Nav implements BackupNav {
  @override
  final finder = CopyFinder(BackupPlaces.shared);
  File? merged;

  @override
  void merge(File file, String label) => merged = file;

  @override
  Object? noSuchMethod(Invocation invocation) => null;
}

/// Choosing what to do with the latest copy, while the library changes.
void main() {
  late Directory tmp;
  late MemoryDrive drive;
  late BackupPlaces places;
  late _Nav nav;

  setUp(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    GoogleFonts.config.allowRuntimeFetching = false;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockStreamHandler(
          const EventChannel('dev.fluttercommunity.plus/connectivity_status'),
          MockStreamHandler.inline(onListen: (_, _) {}),
        );
    tmp = await Directory.systemTemp.createTemp('encore_restore_page');
    await AppStorage.init(dir: tmp);
    await Library.load();
    Library.shared.add(const Score(id: 1, title: 'One', file: 'scores/1.pdf'));
    AppStorage.file('scores/1.pdf')
      ..createSync(recursive: true)
      ..writeAsStringSync('one');
    drive = MemoryDrive();
    places = BackupPlaces.shared = BackupPlaces(
      open: (_) async => drive,
      metered: () async => false,
    );
    LibraryRestore.shared = LibraryRestore();
    expect(await places.save('device'), isTrue);
    nav = _Nav();
    await nav.finder.look();
  });

  tearDown(() async {
    nav.finder.dispose();
    places.reset();
    await places.settled();
    BackupPlaces.shared = BackupPlaces();
    LibraryRestore.shared = LibraryRestore();
    await Library.close();
    AppStorage.reset();
    Library.shared = Library.sample();
    // A last write may still be landing in it.
    for (var i = 0; tmp.existsSync() && i < 20; i++) {
      try {
        await tmp.delete(recursive: true);
      } on FileSystemException {
        await Future<void>.delayed(const Duration(milliseconds: 50));
      }
    }
  });

  Future<void> open(WidgetTester tester) => tester.pumpWidget(
    LocalizedApp(
      home: Scaffold(
        body: SingleChildScrollView(
          child: RestorePage(
            nav: nav,
            group: groupCopies(nav.finder.found).single,
          ),
        ),
      ),
    ),
  );

  /// Something changes, and the app is put away for a moment.
  Future<void> changeAndHide(WidgetTester tester, int id) async {
    await tester.runAsync(() async {
      Library.shared.add(Score(id: id, title: 'New $id'));
      withClock(Clock.fixed(DateTime.now().add(const Duration(hours: 1))), () {
        for (final s in [
          AppLifecycleState.inactive,
          AppLifecycleState.hidden,
          AppLifecycleState.inactive,
          AppLifecycleState.resumed,
        ]) {
          tester.binding.handleAppLifecycleStateChanged(s);
        }
      });
      await places.settled();
    });
    await tester.pump();
  }

  testWidgets('nothing replaces the copy while its page is open', (
    tester,
  ) async {
    places.start();
    await open(tester);
    drive.uploads.clear();
    await changeAndHide(tester, 2);
    expect(drive.uploads, isEmpty);
    await tester.runAsync(
      () => LibraryRestore.shared.start(
        nav.finder.found.keys.single.where,
        nav.finder.found.values.single.single,
      ),
    );
    expect(Library.shared.scores.single.title, 'One');

    await tester.pumpWidget(const SizedBox());
    await changeAndHide(tester, 3);
    expect(drive.uploads, isNotEmpty);
    places.reset();
  });

  testWidgets('when it was replaced all the same, the list is read again', (
    tester,
  ) async {
    await open(tester);
    await tester.runAsync(() async {
      Library.shared.add(const Score(id: 2, title: 'New'));
      // As the background backup does, which this one hears nothing of.
      final other = BackupPlaces(
        open: (_) async => drive,
        metered: () async => false,
      )..load();
      expect(await other.save('device'), isTrue);
      other.dispose();
    });
    final before = nav.finder.found.values.single.single.made;
    await tester.tap(find.text('Replace library'));
    for (var i = 0; i < 100; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await tester.pump();
      if (nav.finder.found.values.single.single.made != before) break;
    }
    expect(find.textContaining('Part of this backup is missing'), findsOne);
    expect(nav.finder.found.values.single.single.made, isNot(before));
    expect(Library.shared.scores, hasLength(2));
  });
}
