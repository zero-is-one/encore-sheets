import 'dart:io';

import 'package:encore_sheets/core/library/library.dart';
import 'package:encore_sheets/core/models/score.dart';
import 'package:encore_sheets/core/storage/app_storage.dart';
import 'package:encore_sheets/features/backup/backup_actions.dart';
import 'package:encore_sheets/features/backup/backup_nav.dart';
import 'package:encore_sheets/features/backup/pages/save_file_page.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../../../helpers/localized_app.dart';

/// What the page asks of the card.
class _Nav implements BackupNav {
  String? told;
  bool left = false;

  @override
  void toast(String message) => told = message;

  @override
  void pop() => left = true;

  @override
  int? get libraryBytes => null;

  @override
  int? get audioBytes => null;

  @override
  Object? noSuchMethod(Invocation invocation) => null;
}

/// Saving a backup file under a name of the user's own.
void main() {
  late Directory tmp;
  late Directory out;

  setUp(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    GoogleFonts.config.allowRuntimeFetching = false;
    tmp = await Directory.systemTemp.createTemp('encore_save_file');
    out = Directory('${tmp.path}${Platform.pathSeparator}out')..createSync();
    await AppStorage.init(dir: tmp);
    await Library.load();
    Library.shared.add(const Score(id: 1, title: 'One'));
  });

  tearDown(() async {
    await Library.close();
    AppStorage.reset();
    Library.shared = Library.sample();
    for (var i = 0; tmp.existsSync() && i < 20; i++) {
      try {
        await tmp.delete(recursive: true);
      } on FileSystemException {
        await Future<void>.delayed(const Duration(milliseconds: 50));
      }
    }
  });

  File file(String name) => File('${out.path}${Platform.pathSeparator}$name');

  Future<void> until(WidgetTester tester, bool Function() done) async {
    for (var i = 0; i < 300 && !done(); i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await tester.pump();
    }
    expect(done(), isTrue);
    await tester.pump(const Duration(seconds: 1));
  }

  testWidgets(
    'it can be found again, and replaces a file only when told to',
    (tester) async {
      tester.view.physicalSize = const Size(800, 1200);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      var typed = 'Before the concert';
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('plugins.flutter.io/file_selector'),
        (_) async => file(typed).path,
      );
      final nav = _Nav();
      await tester.pumpWidget(
        LocalizedApp(
          home: Scaffold(body: SaveFilePage(nav: nav)),
        ),
      );
      Future<void> save() async {
        nav.told = null;
        await tester.tap(find.textContaining('Save file'));
        await tester.pump();
      }

      await save();
      await until(tester, () => nav.told != null);
      final zip = file('Before the concert.zip');
      expect(zip.existsSync(), isTrue);
      expect(file(typed).existsSync(), isFalse);

      zip.writeAsStringSync('theirs');
      final question = find.text('Replace “Before the concert.zip”?');
      await save();
      await until(tester, () => question.evaluate().isNotEmpty);
      await tester.tap(find.text('Cancel'));
      await tester.pump(const Duration(seconds: 1));
      expect(zip.readAsStringSync(), 'theirs');
      expect(nav.told, isNull);

      await save();
      await until(tester, () => question.evaluate().isNotEmpty);
      await tester.tap(find.text('Replace'));
      await until(tester, () => nav.told != null);
      expect(zip.lengthSync(), greaterThan(100));

      // The save dialog asked about this one itself.
      typed = 'Before the concert.ZIP';
      await save();
      await until(tester, () => nav.told != null);
      expect(out.listSync(), hasLength(1));
    },
    // The other save dialogs see to it themselves.
    skip: !Platform.isWindows,
  );

  testWidgets('an earlier backup that had to move is said where it is', (
    tester,
  ) async {
    final nav = _Nav();
    await tester.pumpWidget(
      LocalizedApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: SaveFilePage(
              nav: nav,
              make:
                  ({
                    required audio,
                    required settings,
                    required bindings,
                    required replace,
                  }) => throw const EarlierBackupMoved(
                    '/docs/Mine (earlier).zip',
                    FileSystemException('gone'),
                  ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.textContaining('Save file'));
    await tester.pump(const Duration(seconds: 1));
    expect(nav.told, startsWith('Backup failed.'));
    await tester.pump(const Duration(minutes: 1));
    expect(find.textContaining('/docs/Mine (earlier).zip'), findsOneWidget);
    expect(nav.left, isFalse);
  });
}
