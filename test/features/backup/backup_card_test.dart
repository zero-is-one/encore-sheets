import 'dart:io';

import 'package:encore_sheets/core/library/library.dart';
import 'package:encore_sheets/core/storage/app_storage.dart';
import 'package:encore_sheets/core/storage/auto_backup.dart';
import 'package:encore_sheets/core/storage/backup.dart';
import 'package:encore_sheets/core/storage/backup_parts.dart';
import 'package:encore_sheets/features/backup/backup_card.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/localized_app.dart';

/// Writes each document.
void _put(Map<String, Map<String, Object?>> docs) {
  for (final MapEntry(:key, :value) in docs.entries) {
    AppStorage.write(key, value);
  }
}

Widget _host(Widget card) => LocalizedApp(
  home: Scaffold(
    body: Stack(children: [Positioned.fill(child: card)]),
  ),
);

/// Opens the page for backup files on this device.
Future<void> _openFiles(WidgetTester tester) async {
  await tester.tap(find.text('Backup files on this device'));
  await tester.pump();
}

void main() {
  setUp(() => GoogleFonts.config.allowRuntimeFetching = false);

  group('backups', () {
    late Directory tmp;

    setUp(() async {
      tmp = await Directory.systemTemp.createTemp('encore_backup');
      await AppStorage.init(dir: tmp);
      await Library.load();
      await Library.replaceWith(Library.sample());
    });

    tearDown(() async {
      await Library.close();
      AppStorage.reset();
      await tmp.delete(recursive: true);
    });

    test('a full backup restores the library and its PDFs', () async {
      final count = Library.shared.scores.length;
      await AppStorage.file('scores/1.pdf').create(recursive: true);
      await AppStorage.file('scores/1.pdf').writeAsString('pdf');
      final zip = await Backups.create(full: true);
      expect(Backups.last, isNotNull);

      // Lose a score and the PDF, then restore.
      await Library.replaceWith(Library.fromJson({'scores': <Object?>[]}));
      AppStorage.file('scores/1.pdf').deleteSync();
      await Backups.restore(zip);

      expect(Library.shared.scores, hasLength(count));
      expect(AppStorage.file('scores/1.pdf').readAsStringSync(), 'pdf');
      // Restoring took a snapshot first.
      expect(await Backups.snapshots(), isNotEmpty);
    });

    test('a backup written to a file restores, and can leave settings '
        'out', () async {
      AppStorage.write('prefs', {'theme': 'mine'});
      await AppStorage.file('scores/1.pdf').create(recursive: true);
      await AppStorage.file('scores/1.pdf').writeAsString('pdf');
      final out = File('${tmp.path}/b.zip');
      final bytes = await Backups.writeFull(out, settings: false);
      expect(bytes, out.lengthSync());
      expect(Backups.last?.bytes, bytes);

      AppStorage.write('prefs', {'theme': 'now'});
      AppStorage.file('scores/1.pdf').deleteSync();
      await Backups.restoreFile(out);

      expect(AppStorage.file('scores/1.pdf').readAsStringSync(), 'pdf');
      // The backup had no settings, so this device's stayed.
      expect(AppStorage.read('prefs')?['theme'], 'now');
    });

    test('app settings and bindings each go in, or stay, on their own; '
        'per-score MIDI stays with the library', () async {
      _put({
        'prefs': {
          'theme': 'old',
          'keys': {'next': 'old'},
        },
        'midi': {
          'bindings': {'next': 'old'},
          'scores': {
            '1': {'output': 'old'},
          },
        },
        'ai': {'servers': 'old'},
        'device': {'id': 'this-one'},
      });
      final out = File('${tmp.path}/b.zip');
      // Made twice: the record of the first must not hide the backup's
      // own description.
      await Backups.writeFull(out, settings: false);
      await Backups.writeFull(out, settings: false);
      expect(await Backups.partsIn(out), {BackupPart.bindings});

      _put({
        'prefs': {
          'theme': 'now',
          'keys': {'next': 'now'},
        },
        'midi': {
          'bindings': {'next': 'now'},
          'scores': {
            '1': {'output': 'now'},
          },
        },
        'ai': {'servers': 'now'},
        'device': {'id': 'other'},
      });
      await Backups.restoreFile(out);

      // Not in the backup: this device's settings stay.
      expect(AppStorage.read('prefs')?['theme'], 'now');
      expect(AppStorage.read('ai')?['servers'], 'now');
      // In it: the bindings, the keyboard keys among them.
      expect(AppStorage.read('prefs')?['keys'], {'next': 'old'});
      expect(AppStorage.read('midi')?['bindings'], {'next': 'old'});
      expect((AppStorage.read('midi')?['scores'] as Map?)?['1'], {
        'output': 'old',
      });
      // The device's identity is never replaced.
      expect(AppStorage.read('device')?['id'], 'other');

      // Leaving the bindings out keeps this device's, but the library's
      // per-score MIDI still comes back.
      await Backups.writeFull(out);
      expect(await Backups.partsIn(out), BackupPart.values.toSet());
      _put({
        'prefs': {
          'theme': 'later',
          'keys': {'next': 'later'},
        },
        'midi': {
          'bindings': {'next': 'later'},
          'scores': {
            '1': {'output': 'later'},
          },
        },
      });
      await Backups.restoreFile(out, bindings: false);
      expect(AppStorage.read('prefs')?['theme'], 'now');
      expect(AppStorage.read('prefs')?['keys'], {'next': 'later'});
      expect(AppStorage.read('midi')?['bindings'], {'next': 'later'});
      expect((AppStorage.read('midi')?['scores'] as Map?)?['1'], {
        'output': 'old',
      });
    });

    test('older backups: settings true or false, bindings always', () {
      expect(BackupContents.fromInfo({'settings': true}), {
        BackupPart.settings,
        BackupPart.bindings,
      });
      expect(BackupContents.fromInfo({'settings': false}), {
        BackupPart.bindings,
      });
      expect(
        BackupContents.fromInfo({'settings': false, 'bindings': false}),
        isEmpty,
      );
    });

    group('automatic', () {
      late AutoBackup auto;

      setUp(() {
        auto = AutoBackup.shared..reset();
        auto.folderPath = '${tmp.path}/backups';
      });

      tearDown(() => auto.reset());

      test('is due at once, then a day, week or month later', () async {
        auto.on = false;
        expect(auto.nextDue, isNull);
        auto
          ..every = BackupEvery.week
          ..on = true;
        // Turning it on made the first one.
        await Future<void>.delayed(Duration.zero);
        while (auto.running) {
          await Future<void>.delayed(const Duration(milliseconds: 20));
        }
        expect(await auto.list(), hasLength(1));
        final next = auto.nextDue!;
        final now = DateTime.now();
        expect(next, DateTime(now.year, now.month, now.day + 7));
        // Not due again yet.
        await auto.runIfDue();
        expect(await auto.list(), hasLength(1));
      });

      test('settings survive a restart, beside the library', () {
        auto
          ..keep = 5
          ..every = BackupEvery.month
          ..settings = false
          ..bindings = false;
        auto
          ..reset()
          ..load();
        expect(auto.keep, 5);
        expect(auto.every, BackupEvery.month);
        expect(auto.settings, isFalse);
        expect(auto.bindings, isFalse);
        expect(File('${tmp.path}/backups.json').existsSync(), isTrue);
      });

      test('keeps only the newest automatic backups', () async {
        final dir = Directory('${tmp.path}/backups')..createSync();
        for (var i = 1; i <= 4; i++) {
          File(
              '${dir.path}/${AutoBackup.fileName(DateTime(2026, 1, i), automatic: true)}',
            )
            ..writeAsStringSync('old')
            ..setLastModifiedSync(DateTime(2026, 1, i));
        }
        File('${dir.path}/${AutoBackup.fileName(DateTime(2025, 1, 1))}')
          ..writeAsStringSync('manual')
          ..setLastModifiedSync(DateTime(2025, 1, 1));
        AppStorage.write('library', Library.shared.toJson());
        auto
          ..keep = 2
          ..on = true;
        await Future<void>.delayed(Duration.zero);
        while (auto.running) {
          await Future<void>.delayed(const Duration(milliseconds: 20));
        }
        final left = await auto.list();
        expect(left.where((b) => b.automatic), hasLength(2));
        // The manual one is never deleted.
        expect(left.where((b) => !b.automatic), hasLength(1));
      });
    });
  });

  testWidgets('shows Never before the first backup; restore asks first', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_host(BackupCard(onClose: () {})));
    await _openFiles(tester);
    expect(find.text('Never'), findsOneWidget);
    // Both parts can be left out of backups, and out of a restore.
    expect(find.text('App settings'), findsOneWidget);
    expect(find.text('Pedal & MIDI bindings'), findsOneWidget);
    expect(find.text('Restore app settings'), findsOneWidget);
    expect(find.text('Restore pedal & MIDI bindings'), findsOneWidget);
    await tester.tap(find.text('Restore from file…'));
    await tester.pump();
    expect(find.textContaining('Replace this library'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pump();
    expect(find.textContaining('Replace this library'), findsNothing);
  });

  testWidgets('Restore points to Sync › Merge from a backup', (tester) async {
    tester.view.physicalSize = const Size(1200, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    var opened = 0;
    await tester.pumpWidget(
      _host(BackupCard(onClose: () {}, onOpenMerge: () => opened++)),
    );
    await _openFiles(tester);
    await tester.tap(
      find.text(
        'To merge a backup into this library instead, use Sync › Merge '
        'from a backup',
      ),
    );
    expect(opened, 1);
  });

  for (final (width, columns) in [(800.0, 1), (1300.0, 2)]) {
    testWidgets('automatic backups: settings show when on; $columns '
        'column(s) at $width wide', (tester) async {
      tester.view.physicalSize = Size(width, 1400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final auto = AutoBackup.shared
        ..reset()
        ..on = false;
      addTearDown(auto.reset);
      await tester.pumpWidget(_host(BackupCard(onClose: () {}, auto: auto)));
      await _openFiles(tester);
      expect(find.text('How often'), findsNothing);
      // Turned on in the model (no library here, so nothing is written).
      auto.on = true;
      await tester.pump();
      expect(find.text('How often'), findsOneWidget);
      expect(find.text('Last 3'), findsOneWidget);
      await tester.tap(find.bySemanticsLabel('Keep more'));
      await tester.pump();
      expect(find.text('Last 4'), findsOneWidget);
      await tester.tap(find.text('Monthly'));
      await tester.pump();
      expect(auto.every, BackupEvery.month);

      // Restore sits beside the backup settings, or under them.
      final create = tester.getTopLeft(find.text('Create backup'));
      final restore = tester.getTopLeft(find.text('Restore from file…'));
      if (columns == 2) {
        expect(restore.dx, greaterThan(create.dx + 300));
      } else {
        expect(restore.dy, greaterThan(create.dy));
      }
      expect(tester.takeException(), isNull);
    });
  }
}
