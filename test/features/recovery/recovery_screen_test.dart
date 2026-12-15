import 'dart:io';

import 'package:encore_sheets/core/library/library.dart';
import 'package:encore_sheets/core/models/score.dart';
import 'package:encore_sheets/core/storage/app_storage.dart';
import 'package:encore_sheets/core/storage/auto_backup.dart';
import 'package:encore_sheets/core/storage/backup.dart';
import 'package:encore_sheets/core/storage/library_recovery.dart';
import 'package:encore_sheets/features/recovery/recovery_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/localized_app.dart';

void main() {
  for (final size in const [Size(390, 800), Size(800, 1280), Size(1280, 700)]) {
    testWidgets('a damaged library comes back from a snapshot at $size', (
      tester,
    ) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      late Directory tmp;
      late LibraryFailure failure;
      await tester.runAsync(() async {
        tmp = await Directory.systemTemp.createTemp('encore_recovery_ui');
        await LibraryRecovery.open(dir: tmp);
        AutoBackup.shared
          ..reset()
          ..folderPath = '${tmp.path}/backups';
        Library.shared.add(const Score(id: 1, title: 'Study', composer: ''));
        AppStorage.file('scores/1.pdf').createSync(recursive: true);
        await Backups.snapshot(Backups.daily);
        await Library.close();
        AppStorage.closeDatabase();
        AppStorage.file('library.db').writeAsStringSync('junk' * 1000);
        failure = (await LibraryRecovery.open(dir: tmp))!;
      });

      var opened = 0;
      await tester.pumpWidget(
        LocalizedApp(
          home: RecoveryScreen(failure: failure, onOpened: () => opened++),
        ),
      );
      Future<void> until(Finder f) async {
        for (var i = 0; i < 100 && f.evaluate().isEmpty; i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 50)),
          );
          await tester.pump();
        }
        expect(f, findsOneWidget);
      }

      await until(find.textContaining('Daily snapshot'));
      expect(find.text('Your library didn’t open'), findsOneWidget);
      expect(find.textContaining('Your 1 PDF is still'), findsOneWidget);
      expect(find.text('Open the library as it is'), findsNothing);

      // Starting again from the PDFs asks first.
      final rebuild = find.text('Start again from the PDFs');
      await tester.ensureVisible(rebuild);
      await tester.tap(rebuild);
      await tester.pump();
      expect(find.textContaining('without markings or setlists'), findsOne);
      await tester.ensureVisible(find.text('Cancel'));
      await tester.tap(find.text('Cancel'));
      await tester.pump();

      await tester.ensureVisible(find.text('Open'));
      await tester.tap(find.text('Open'));
      await tester.pump();
      await until(find.text('Your library is back'));
      expect(find.text('It holds 1 score.'), findsOneWidget);
      await tester.tap(find.text('Open library'));
      expect(opened, 1);
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(const SizedBox());
      await tester.runAsync(() async {
        AutoBackup.shared.reset();
        await Library.close();
        AppStorage.reset();
        await tmp.delete(recursive: true);
      });
    });
  }
}
