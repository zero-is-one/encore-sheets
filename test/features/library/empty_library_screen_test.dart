import 'dart:io';

import 'package:encore_sheets/core/library/library.dart';
import 'package:encore_sheets/core/models/score.dart';
import 'package:encore_sheets/core/storage/app_storage.dart';
import 'package:encore_sheets/features/backup/cloud/icloud_drive.dart';
import 'package:encore_sheets/features/backup/places/backup_folder.dart';
import 'package:encore_sheets/features/backup/places/backup_places.dart';
import 'package:encore_sheets/features/import/widgets/import_menu.dart';
import 'package:encore_sheets/features/library/empty_library_screen.dart';
import 'package:encore_sheets/features/library/widgets/spotlight.dart';
import 'package:encore_sheets/features/reader/reader_screen.dart';
import 'package:encore_sheets/features/reader/widgets/pdf_open_failed_notice.dart';
import 'package:encore_sheets/features/reader/widgets/reader_title_block.dart';
import 'package:encore_sheets/features/trash/trash_card.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/localized_app.dart';
import '../backup/places/memory_drive.dart';

void main() {
  late Directory tmp;

  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('encore_empty');
    await AppStorage.init(dir: tmp);
  });

  tearDown(() async {
    AppStorage.reset();
    Library.shared = Library.sample();
    await tmp.delete(recursive: true);
  });

  test('a new library starts with no scores or setlists', () async {
    await Library.load();
    expect(Library.shared.scores, isEmpty);
    expect(Library.shared.setlists, isEmpty);
    await AppStorage.flush();
    await Library.close();
  });

  Future<void> pump(WidgetTester tester, Size size) async {
    Library.shared = Library.fromJson({
      'version': 2,
      'scores': <Object?>[],
      'setlists': <Object?>[],
    });
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const LocalizedApp(home: EmptyLibraryScreen()));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(seconds: 2));
  }

  for (final (name, size) in [
    ('tablet portrait', const Size(820, 1180)),
    ('tablet landscape', const Size(1180, 820)),
    ('small window', const Size(560, 640)),
  ]) {
    testWidgets('$name: two ways to begin; a new library opens the Import '
        'menu, with Import lit', (tester) async {
      await pump(tester, size);
      expect(find.textContaining('Welcome to'), findsOneWidget);
      expect(find.text('Restore my library'), findsOneWidget);
      expect(find.byType(ImportMenu), findsNothing);

      await tester.tap(find.text('Start a new library'));
      await tester.pump();
      await tester.pump();
      expect(find.byType(ImportMenu), findsOneWidget);
      expect(find.byType(ReaderTitleBlock), findsNothing);
      expect(find.textContaining('Welcome to'), findsNothing);
      final import = find.byTooltip('Import');
      if (import.evaluate().isNotEmpty) {
        final spot = tester
            .widgetList<CustomPaint>(find.byType(CustomPaint))
            .map((p) => p.painter)
            .whereType<SpotlightPainter>()
            .single;
        final button = tester.getRect(import);
        expect(spot.hole.contains(button.topLeft), isTrue);
        expect(spot.hole.contains(button.bottomRight), isTrue);
      }

      // Outside the menu: back to the choice.
      await tester.tapAt(Offset(size.width - 8, size.height - 8));
      await tester.pump();
      expect(find.byType(ImportMenu), findsNothing);
      expect(find.textContaining('Welcome to'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('Restore asks where the backup is; closing goes back', (
    tester,
  ) async {
    await pump(tester, const Size(820, 1180));
    await tester.tap(find.text('Restore my library'));
    await tester.pump();
    expect(find.text('Where is your backup?'), findsOneWidget);
    expect(find.text('A backup file'), findsOneWidget);
    await tester.tap(find.byTooltip('Close'));
    await tester.pump();
    expect(find.text('Where is your backup?'), findsNothing);
    expect(find.text('Start a new library'), findsOneWidget);
  });

  testWidgets('what was deleted can be recovered, and then opens', (
    tester,
  ) async {
    await pump(tester, const Size(560, 640));
    expect(find.text('Open Trash'), findsNothing);

    Library.shared
      ..add(const Score(id: 1, title: 'Waltz', composer: 'Anna'))
      ..trashScores([1]);
    await tester.pump();
    await tester.ensureVisible(find.text('Open Trash'));
    await tester.tap(find.text('Open Trash'));
    await tester.pump();
    expect(find.text('Waltz'), findsOneWidget);
    // Closed as it is: back to the choice.
    await tester.tap(find.byTooltip('Close'));
    await tester.pump();
    expect(find.byType(TrashCard), findsNothing);
    expect(find.text('Start a new library'), findsOneWidget);

    await tester.ensureVisible(find.text('Open Trash'));
    await tester.tap(find.text('Open Trash'));
    await tester.pump();
    await tester.tap(find.text('Recover'));
    await tester.pump();
    await tester.tap(find.byTooltip('Close'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(tester.widget<ReaderScreen>(find.byType(ReaderScreen)).score.id, 1);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('Undo of removing the only score opens it again', (tester) async {
    Library.shared = Library.fromJson({
      'version': 2,
      'scores': <Object?>[],
      'setlists': <Object?>[],
    })..add(const Score(id: 1, title: 'Waltz', composer: 'Anna'));
    await tester.pumpWidget(
      LocalizedApp(
        home: PdfOpenFailedNotice(
          score: Library.shared.byId(1),
          onRetry: () {},
          onOpenLibrary: () {},
        ),
      ),
    );
    await tester.tap(find.text('Remove from library…'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.text('Remove'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(EmptyLibraryScreen), findsOneWidget);

    // What comes in otherwise leaves the choice as it is.
    Library.shared.add(const Score(id: 2, title: 'Reel', composer: 'Ben'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(EmptyLibraryScreen), findsOneWidget);

    await tester.tap(find.text('Undo'));
    await tester.pump();
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(EmptyLibraryScreen), findsNothing);
    expect(tester.widget<ReaderScreen>(find.byType(ReaderScreen)).score.id, 1);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('a backup found in iCloud is offered by name', (tester) async {
    ICloud.debugOffered = true;
    addTearDown(() => ICloud.debugOffered = null);
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      ICloud.channel,
      (call) async => call.method == 'signedIn',
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        ICloud.channel,
        null,
      ),
    );
    final drive = MemoryDrive();
    final made = BackupCopy(
      deviceId: 'a',
      deviceName: 'Studio iPad',
      made: DateTime.now(),
      scores: 312,
      setlists: 14,
      files: const [],
    );
    drive.files[BackupFolder.copyAt('a', made.made)] = (
      bytes: made.encode(),
      at: made.made,
    );
    BackupPlaces.shared = BackupPlaces(open: (_) async => drive);
    addTearDown(() => BackupPlaces.shared = BackupPlaces());
    await pump(tester, const Size(1180, 820));
    expect(find.textContaining('Welcome'), findsOneWidget);
    expect(find.text('Restore 312 scores'), findsOneWidget);
    expect(find.textContaining('Studio'), findsOneWidget);
    await tester.tap(find.text('Restore 312 scores'));
    await tester.pump();
    await tester.pump();
    expect(find.text('Backup found'), findsOneWidget);
  });
}
