import 'dart:io';

import 'package:encore_sheets/core/library/library.dart';
import 'package:encore_sheets/core/models/score.dart';
import 'package:encore_sheets/core/storage/app_storage.dart';
import 'package:encore_sheets/core/storage/backup.dart';
import 'package:encore_sheets/core/storage/library_recovery.dart';
import 'package:encore_sheets/features/recovery/recovery_screen.dart';
import 'package:encore_sheets/features/recovery/widgets/recovery_copy_list.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/localized_app.dart';

void main() {
  testWidgets('a copy of another device’s library says whose it is', (
    tester,
  ) async {
    RecoveryCopy copy(String? device) => (
      device: device,
      made: DateTime(2026, 5, 4),
      kind: RecoveryKind.automatic,
      scores: 2,
      open: () => throw UnimplementedError(),
    );
    await tester.pumpWidget(
      LocalizedApp(
        home: Material(
          child: RecoveryCopyList(
            copies: [copy(null), copy('Anna’s iPad')],
            onOpen: (_) {},
            onBrowse: () {},
          ),
        ),
      ),
    );
    expect(find.text('Automatic backup · 2 scores'), findsOneWidget);
    expect(
      find.text('Anna’s iPad · Automatic backup · 2 scores'),
      findsOneWidget,
    );
  });

  testWidgets('a library folder that can’t be reached says so, and what is '
      'there once it can', (tester) async {
    late Directory tmp;
    late LibraryFailure failure;
    await tester.runAsync(() async {
      tmp = await Directory.systemTemp.createTemp('encore_unreachable');
      // A file where the folder should be.
      final base = File('${tmp.path}/base')..createSync();
      failure = (await LibraryRecovery.open(dir: Directory(base.path)))!;
      base.deleteSync();
      File('${base.path}/library/scores/1.pdf').createSync(recursive: true);
    });
    expect(failure.trouble, LibraryTrouble.unreachable);
    const channel = MethodChannel('plugins.flutter.io/path_provider');
    final messenger = tester.binding.defaultBinaryMessenger
      ..setMockMethodCallHandler(channel, (_) async => '${tmp.path}/base');
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));

    await tester.pumpWidget(
      LocalizedApp(
        home: RecoveryScreen(failure: failure, onOpened: () {}),
      ),
    );
    expect(tester.takeException(), isNull);
    final retry = find.text('Try again');
    expect(retry, findsOneWidget);
    expect(find.text('Start again from the PDFs'), findsNothing);

    await tester.tap(retry);
    for (var i = 0; i < 50 && retry.evaluate().isNotEmpty; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pump();
    }
    expect(find.textContaining('Your 1 PDF is still'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await tester.runAsync(() async {
      await Library.close();
      AppStorage.reset();
      await tmp.delete(recursive: true);
    });
  });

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
        Library.shared.add(const Score(id: 1, title: 'Study', composer: ''));
        AppStorage.file('scores/1.pdf').createSync(recursive: true);
        await Backups.snapshot(Backups.daily);
        // Of a copy in a backup place.
        final made = (await Backups.snapshots()).single.file;
        final zip = await made.copy('${tmp.path}/${Backups.recoveryZip}');
        LibraryRecovery.backups = () async => [
          (
            device: null,
            made: DateTime.now().add(const Duration(hours: 1)),
            kind: RecoveryKind.manual,
            scores: 1,
            open: () async => zip,
          ),
        ];
        addTearDown(() => LibraryRecovery.backups = null);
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

      await tester.ensureVisible(find.text('Open').first);
      await tester.tap(find.text('Open').first);
      await tester.pump();
      await until(find.text('Your library is back'));
      expect(find.text('It holds 1 score.'), findsOneWidget);
      expect(File('${tmp.path}/${Backups.recoveryZip}').existsSync(), isFalse);
      await tester.runAsync(() async {
        expect(await Backups.snapshots(), hasLength(1));
      });
      await tester.tap(find.text('Open library'));
      expect(opened, 1);
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(const SizedBox());
      await tester.runAsync(() async {
        await Library.close();
        AppStorage.reset();
        await tmp.delete(recursive: true);
      });
    });
  }
}
