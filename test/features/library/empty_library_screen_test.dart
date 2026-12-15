import 'dart:io';

import 'package:encore_sheets/core/library/library.dart';
import 'package:encore_sheets/core/storage/app_storage.dart';
import 'package:encore_sheets/features/backup/cloud/cloud_backup.dart';
import 'package:encore_sheets/features/backup/cloud/cloud_backup_folder.dart';
import 'package:encore_sheets/features/backup/cloud/icloud_drive.dart';
import 'package:encore_sheets/features/import/widgets/import_menu.dart';
import 'package:encore_sheets/features/library/empty_library_screen.dart';
import 'package:encore_sheets/features/library/widgets/spotlight.dart';
import 'package:encore_sheets/features/reader/widgets/reader_title_block.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/localized_app.dart';
import '../backup/cloud/memory_drive.dart';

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
    final made = CloudBackupInfo(
      deviceId: 'a',
      deviceName: 'Studio iPad',
      made: DateTime.now(),
      scores: 312,
      setlists: 14,
      files: const [],
    );
    drive.files[CloudBackupFolder.backupAt('a', made.made)] = (
      bytes: made.encode(),
      at: made.made,
    );
    CloudBackup.shared = CloudBackup(open: (_) async => drive);
    addTearDown(() => CloudBackup.shared = CloudBackup());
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
