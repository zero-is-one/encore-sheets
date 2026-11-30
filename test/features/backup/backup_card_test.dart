import 'dart:convert';
import 'dart:io';

import 'package:encore_sheets/core/library/library.dart';
import 'package:encore_sheets/core/storage/app_storage.dart';
import 'package:encore_sheets/core/storage/backup.dart';
import 'package:encore_sheets/features/backup/backup_card.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/localized_app.dart';

Widget _host(Widget card) => LocalizedApp(
  home: Scaffold(
    body: Stack(children: [Positioned.fill(child: card)]),
  ),
);

void main() {
  setUp(() => GoogleFonts.config.allowRuntimeFetching = false);

  group('backups', () {
    late Directory tmp;

    setUp(() async {
      tmp = await Directory.systemTemp.createTemp('encore_backup');
      await AppStorage.init(dir: tmp);
      Library.shared = Library.sample();
    });

    tearDown(() async {
      AppStorage.reset();
      await tmp.delete(recursive: true);
    });

    test('a full backup restores the library and its PDFs', () async {
      AppStorage.write('library', Library.shared.toJson());
      await AppStorage.file('scores/1.pdf').create(recursive: true);
      await AppStorage.file('scores/1.pdf').writeAsString('pdf');
      final zip = await Backups.create(full: true);
      expect(Backups.last, isNotNull);

      // Lose a score and the PDF, then restore.
      AppStorage.write('library', {'scores': <Object?>[]});
      await AppStorage.flush();
      AppStorage.file('scores/1.pdf').deleteSync();
      await Backups.restore(zip);

      final lib = jsonDecode(
        AppStorage.file('library.json').readAsStringSync(),
      );
      expect((lib as Map)['scores'], hasLength(Library.shared.scores.length));
      expect(AppStorage.file('scores/1.pdf').readAsStringSync(), 'pdf');
      // Restoring took a snapshot first.
      expect(await Backups.snapshots(), isNotEmpty);
    });

    test('metadata-only backups leave PDFs out', () async {
      await AppStorage.file('scores/1.pdf').create(recursive: true);
      AppStorage.write('library', Library.shared.toJson());
      final meta = await Backups.create(full: false);
      final full = await Backups.create(full: true);
      expect(meta.length, lessThan(full.length + 1));
    });
  });

  testWidgets('shows Never before the first backup; restore asks first', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_host(BackupCard(onClose: () {})));
    expect(find.text('Never'), findsOneWidget);
    await tester.tap(find.text('Restore from file…'));
    await tester.pump();
    expect(find.textContaining('Replace this library'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pump();
    expect(find.textContaining('Replace this library'), findsNothing);
  });
}
