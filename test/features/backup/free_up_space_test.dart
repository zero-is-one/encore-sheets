import 'dart:io';

import 'package:encore_sheets/core/library/library.dart';
import 'package:encore_sheets/core/storage/app_storage.dart';
import 'package:encore_sheets/core/storage/auto_backup.dart';
import 'package:encore_sheets/core/storage/backup.dart';
import 'package:encore_sheets/core/storage/disk_space.dart';
import 'package:encore_sheets/features/backup/widgets/free_up_space.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/localized_app.dart';

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);
  late Directory tmp;

  setUp(() async {
    DiskSpace.fake = (_) => 50 * 1024 * 1024;
    tmp = await Directory.systemTemp.createTemp('free_up');
    await AppStorage.init(dir: tmp);
    await Library.load();
    AutoBackup.shared
      ..reset()
      ..folderPath = '${tmp.path}/backups';
    Directory('${tmp.path}/backups').createSync();
  });

  tearDown(() async {
    AutoBackup.shared.reset();
    await Library.close();
    AppStorage.reset();
    DiskSpace.fake = null;
    await tmp.delete(recursive: true);
  });

  Future<void> put(int day, {bool automatic = true}) async {
    final t = DateTime(2026, 1, day);
    final f = File(
      '${tmp.path}/backups/${AutoBackup.fileName(t, automatic: automatic)}',
    );
    await Backups.writeFull(f);
    f.setLastModifiedSync(t);
  }

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 15; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 40)),
      );
      await tester.pump();
    }
  }

  Future<void> open(WidgetTester tester) async {
    await tester.pumpWidget(
      LocalizedApp(
        home: Scaffold(body: FreeUpSpace(onClose: () {})),
      ),
    );
    await settle(tester);
  }

  testWidgets('deletes the older automatic backups, after asking', (
    tester,
  ) async {
    await tester.runAsync(() async {
      await put(1);
      await put(2);
      await put(3);
      await put(4, automatic: false);
    });
    await open(tester);
    expect(
      find.textContaining('4 backups on this device take'),
      findsOneWidget,
    );
    expect(find.textContaining('50.0 MB is free'), findsOneWidget);
    expect(
      find.text('Backups you made yourself are left alone.'),
      findsOneWidget,
    );
    await tester.tap(find.textContaining('Delete 2 older backups'));
    await tester.pump();
    Directory folder() => Directory('${tmp.path}/backups');
    expect(folder().listSync(), hasLength(4));
    await tester.tap(find.text('Delete'));
    await settle(tester);
    final left = [for (final f in folder().listSync()) f.path];
    expect(left, hasLength(2));
    expect(left.where((p) => p.contains('2026-01-03')), hasLength(1));
    expect(left.where((p) => p.contains('2026-01-04')), hasLength(1));
    expect(find.textContaining('no older backups to delete'), findsOneWidget);
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('the only backup is not offered', (tester) async {
    await tester.runAsync(() => put(1));
    await open(tester);
    expect(
      find.textContaining('1 backup on this device takes'),
      findsOneWidget,
    );
    expect(find.textContaining('no older backups to delete'), findsOneWidget);
    await tester.pump(const Duration(seconds: 1));
  });
}
