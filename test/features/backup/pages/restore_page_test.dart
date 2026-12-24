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
import 'package:encore_sheets/features/backup/widgets/welcome_restore.dart';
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
  String? told;
  bool left = false;

  @override
  void toast(String message) => told = message;

  @override
  void pop() => left = true;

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

  /// Saves the library with one more score, [title], over the copy there, as
  /// the background backup does: the app hears nothing of it.
  Future<void> replaceOutside(WidgetTester tester, String title) =>
      tester.runAsync(() async {
        Library.shared.add(Score(id: Library.shared.nextScoreId, title: title));
        final other = BackupPlaces(
          open: (_) async => drive,
          metered: () async => false,
        )..load();
        expect(await other.save('device'), isTrue);
        other.dispose();
      });

  Future<void> until(WidgetTester tester, bool Function() done) async {
    for (var i = 0; i < 300 && !done(); i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await tester.pump();
    }
    expect(done(), isTrue);
  }

  for (final merge in [false, true]) {
    testWidgets('when it was replaced all the same, one is chosen anew from '
        'the list, ${merge ? 'adding' : 'replacing'}', (tester) async {
      tester.view.physicalSize = const Size(800, 1600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('plugins.flutter.io/path_provider'),
        (_) async => '${tmp.path}/scratch',
      );
      await open(tester);
      final before = nav.finder.found.values.single.single.made;
      await replaceOutside(tester, 'New');
      if (merge) {
        await tester.tap(find.text('Add to this library'));
        await tester.pump();
      }
      await tester.tap(
        find.text(merge ? 'See what changes' : 'Replace library'),
      );
      await until(tester, () => nav.left);
      // Read again before it's left.
      expect(nav.finder.found.values.single.single.made, isNot(before));
      expect(nav.told, contains('Part of this backup is missing'));
      expect(nav.merged, isNull);
      expect(Library.shared.scores, hasLength(2));
    });
  }

  testWidgets('on a new device too, never taking the newest unasked', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final busy = <bool>[];
    await tester.pumpWidget(
      LocalizedApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: WelcomeRestore(
              from: places.places.single.where,
              onCancel: () {},
              onOpen: () {},
              onFile: () {},
              onBusy: busy.add,
            ),
          ),
        ),
      ),
    );
    bool shows(String text) => find.textContaining(text).evaluate().isNotEmpty;
    await until(tester, () => shows('Backup found'));
    await replaceOutside(tester, 'New');
    await tester.tap(find.text('Restore'));
    await until(tester, () => shows('Part of this backup is missing'));
    expect(busy, [true, false]);
    expect(find.text('Restore'), findsNothing);
    await tester.tap(find.text('Latest'));
    await tester.pump();
    expect(shows('Part of this backup is missing'), isFalse);
    expect(shows('2 scores'), isTrue);
    expect(find.text('Restore'), findsOneWidget);
  });
}
