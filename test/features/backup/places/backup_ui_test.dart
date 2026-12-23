import 'dart:convert';
import 'dart:io';

import 'package:encore_sheets/core/device_id.dart';
import 'package:encore_sheets/core/library/library.dart';
import 'package:encore_sheets/core/models/score.dart';
import 'package:encore_sheets/core/storage/app_storage.dart';
import 'package:encore_sheets/core/storage/secret_store.dart';
import 'package:encore_sheets/features/backup/backup_card.dart';
import 'package:encore_sheets/features/backup/places/backup_folder.dart';
import 'package:encore_sheets/features/backup/places/backup_places.dart';
import 'package:encore_sheets/features/backup/places/checkpoints.dart';
import 'package:encore_sheets/features/backup/places/library_restore.dart';
import 'package:encore_sheets/features/backup/widgets/backup_notice.dart';
import 'package:encore_sheets/features/backup/widgets/backup_rows.dart';
import 'package:encore_sheets/features/backup/widgets/welcome_restore.dart';
import 'package:encore_sheets/features/import/cloud/cloud_accounts.dart';
import 'package:encore_sheets/features/import/cloud/cloud_service.dart';
import 'package:encore_sheets/features/sync/cloud/sync_drive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../../../helpers/localized_app.dart';
import 'memory_drive.dart';

void main() {
  late Directory tmp;
  late MemoryDrive drive;
  late MemoryDrive here;
  late CloudAccount account;
  late BackupWhere cloud;

  setUp(() async {
    GoogleFonts.config.allowRuntimeFetching = false;
    tmp = await Directory.systemTemp.createTemp('encore_backup_ui');
    SecretStore.fake = {};
    await AppStorage.init(dir: tmp);
    await Library.load();
    await Library.replaceWith(Library.sample());
    drive = MemoryDrive();
    here = MemoryDrive();
    account = await CloudAccounts.shared.add(
      service: CloudService.webDav,
      name: 'me@home',
    );
    cloud = (kind: PlaceKind.cloud, ref: account.id);
    BackupPlaces.shared = BackupPlaces(
      open: (w) async => w.kind == PlaceKind.device ? here : drive,
      metered: () async => false,
    );
    LibraryRestore.shared = LibraryRestore();
  });

  tearDown(() async {
    BackupPlaces.shared.stop();
    await BackupPlaces.shared.settled();
    LibraryRestore.shared.reset();
    BackupPlaces.shared = BackupPlaces();
    LibraryRestore.shared = LibraryRestore();
    await CloudAccounts.shared.remove(account);
    await Library.close();
    AppStorage.reset();
    Library.shared = Library.sample();
    SecretStore.fake = null;
    // A last write may still be landing in it.
    for (var i = 0; tmp.existsSync() && i < 20; i++) {
      try {
        await tmp.delete(recursive: true);
      } on FileSystemException {
        await Future<void>.delayed(const Duration(milliseconds: 50));
      }
    }
  });

  Future<void> pump(WidgetTester tester, Widget child, Size size) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(LocalizedApp(home: Scaffold(body: child)));
    await tester.pump();
  }

  testWidgets('an incomplete restore shows missing file and can be dismissed', (
    tester,
  ) async {
    final state = File('${tmp.path}/backup-restore.json');
    await tester.runAsync(() async {
      Library.shared.add(
        const Score(id: 900, title: 'Lost', file: 'scores/900.pdf'),
      );
      await AppStorage.flush();
      state.writeAsStringSync(
        jsonEncode({
          'from': whereToJson(cloud),
          'files': 1,
          'bytes': 3,
          'left': [
            {'p': 'scores/900.pdf', 'h': 'x', 's': 3},
          ],
        }),
      );
      LibraryRestore.shared.load();
      await LibraryRestore.shared.resume();
    });
    await pump(tester, BackupNotice(onSetUp: () {}), const Size(340, 600));
    expect(find.text('Restore incomplete'), findsOneWidget);
    expect(find.text('scores/900.pdf'), findsOneWidget);
    expect(find.text('0 of 1 files'), findsOneWidget);
    expect(find.text('Try again'), findsOneWidget);
    await tester.tap(find.text('Close'));
    await tester.pump();
    expect(find.text('Restore incomplete'), findsNothing);
    expect(state.existsSync(), isFalse);
  });

  /// Lets real file and drive work finish, then rebuilds.
  Future<void> settle(WidgetTester tester, bool Function() done) async {
    for (var i = 0; i < 300 && !done(); i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await tester.pump();
    }
    await tester.pump();
  }

  bool shows(String text) => find.text(text).evaluate().isNotEmpty;

  Future<void> tap(WidgetTester tester, String text) async {
    await tester.ensureVisible(find.text(text));
    await tester.pump();
    await tester.tap(find.text(text));
    await tester.pump();
  }

  /// Backs up to the cloud and this device.
  Future<String> both(WidgetTester tester) async {
    late String id;
    await tester.runAsync(() async {
      id = BackupPlaces.shared.add(cloud).id;
      await BackupPlaces.shared.save(id);
      await BackupPlaces.shared.save('device');
    });
    return id;
  }

  /// Documents are written a moment after they change.
  Future<void> written(WidgetTester tester) =>
      tester.pump(const Duration(seconds: 1));

  void putCopy(MemoryDrive on, DateTime made, int scores, {bool kept = false}) {
    final c = BackupCopy(
      deviceId: DeviceId.current,
      deviceName: 'Tablet',
      made: made,
      scores: scores,
      setlists: 0,
      kept: kept,
      files: const [],
    );
    on.files[BackupFolder.pathOf(c)] = (bytes: c.encode(), at: made);
  }

  const sizes = [Size(1300, 900), Size(820, 1180), Size(420, 700)];

  for (final size in sizes) {
    testWidgets('adding a place is the whole setup, at $size', (tester) async {
      await tester.runAsync(() => BackupPlaces.shared.save('device'));
      await pump(tester, BackupCard(onClose: () {}), size);
      expect(find.text('Your library is only on this device'), findsOneWidget);
      expect(find.text('This device'), findsOneWidget);
      await tester.tap(find.text('Add a place').first);
      await tester.pump();
      await tap(tester, 'me@home');
      await settle(tester, () => shows('Your library is backed up'));
      expect(find.text('Your library is backed up'), findsOneWidget);
      expect(BackupPlaces.shared.places, hasLength(2));
      expect(BackupPlaces.shared.places.first.away, isTrue);
      expect(BackupPlaces.shared.prompted, isTrue);
      expect(tester.takeException(), isNull);
      await written(tester);
    });

    testWidgets('every page of a place fits, at $size', (tester) async {
      final id = await both(tester);
      await pump(tester, BackupCard(onClose: () {}), size);
      await tester.tap(find.byType(BackupRow).first);
      await tester.pump();
      await settle(tester, () => shows('Latest'));
      for (final page in ['Schedule', 'What goes in', 'Backups here']) {
        await tap(tester, page);
        expect(tester.takeException(), isNull);
        await tester.tap(find.byTooltip('Back'));
        await tester.pump();
      }

      await tap(tester, 'Schedule');
      expect(find.text('How many to keep'), findsOneWidget);
      await tap(tester, 'Month');
      await tester.tap(find.bySemanticsLabel('Keep more'));
      await tester.pump();
      final p = BackupPlaces.shared.byId(id)!;
      expect((p.every, p.keep), (CheckpointEvery.month, 6));
      expect(find.textContaining('You can go back 6 months.'), findsOneWidget);
      // Nothing to count once they're off.
      await tap(tester, 'Keep older copies too');
      expect(find.text('How many to keep'), findsNothing);
      expect(BackupPlaces.shared.byId('device')!.older, isTrue);
      await tester.tap(find.byTooltip('Back'));
      await tester.pump();
      expect(find.text('Latest copy only'), findsOneWidget);

      await tap(tester, 'Remove this place');
      await tap(tester, 'Remove');
      expect(BackupPlaces.shared.byId(id), isNull);
      expect(find.text('PLACES'), findsOneWidget);
      expect(drive.files, isNotEmpty);
      expect(tester.takeException(), isNull);
      await written(tester);
    });

    testWidgets('a place can be backed up by hand only, at $size', (
      tester,
    ) async {
      final id = await both(tester);
      await pump(tester, BackupCard(onClose: () {}), size);
      await tester.tap(find.byType(BackupRow).first);
      await tester.pump();
      await tap(tester, 'Schedule');
      await tap(tester, 'Manually');
      expect(BackupPlaces.shared.byId(id)!.manual, isTrue);
      expect(BackupPlaces.shared.byId('device')!.manual, isFalse);
      expect(find.text('Keep one from every'), findsNothing);
      expect(find.text('How many to keep'), findsOneWidget);
      expect(
        find.text('You can go back to the 5 backups before your latest.'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
      await tester.tap(find.byTooltip('Back'));
      await tester.pump();
      expect(find.text('Manual, 5 older copies'), findsOneWidget);
      expect(find.text('Up to date'), findsOneWidget);

      BackupPlaces.shared.change(id, (p) => p.audio = false);
      await tester.pump();
      expect(find.text('Last backup: Just now'), findsOneWidget);
      await tester.tap(find.byTooltip('Back'));
      await tester.pump();
      expect(find.text('Manual · Last backup: Just now'), findsOneWidget);
      await tap(tester, 'Back up now');
      await settle(tester, () => shows('Your library is backed up'));
      expect(find.text('Your library is backed up'), findsOneWidget);
      expect(find.text('Back up now'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await written(tester);
    });

    testWidgets('Restore stays as tall with many copies, and its list '
        'scrolls, at $size', (tester) async {
      await both(tester);
      final now = DateTime.now();
      for (var i = 1; i <= 25; i++) {
        putCopy(
          drive,
          DateTime(now.year, now.month, now.day - 7 * i, 12),
          200 + i,
        );
      }
      putCopy(drive, DateTime(now.year, now.month, now.day - 3), 7, kept: true);
      await pump(tester, BackupCard(onClose: () {}), size);
      await tester.tap(find.text('Restore'));
      await settle(tester, () => shows('KEPT BY YOU'));
      final list = find.byKey(const ValueKey('copy-list'));
      expect(tester.getSize(list).height, lessThanOrEqualTo(380));
      expect(
        tester.getSize(list).height,
        lessThanOrEqualTo(size.height * 0.45),
      );
      // What's under the list is in reach without scrolling the card.
      expect(find.text('Somewhere else…').hitTestable(), findsOneWidget);
      final oldest = find.text('225 scores');
      expect(oldest.hitTestable(), findsNothing);
      await tester.drag(list, const Offset(0, -4000));
      await tester.pumpAndSettle();
      expect(oldest.hitTestable(), findsOneWidget);
      await tester.tap(oldest);
      await tester.pump();
      expect(find.text('Replace library'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await written(tester);
    });

    testWidgets('a backup file says how big it gets, at $size', (tester) async {
      await pump(tester, BackupCard(onClose: () {}), size);
      await tap(tester, 'Save a backup file…');
      await settle(
        tester,
        () => find.textContaining('Save file · ').evaluate().isNotEmpty,
      );
      expect(find.text('Recordings & practice tracks'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('a full drive says so and can be tried again', (tester) async {
    drive.error = const DriveError(DriveProblem.full);
    await both(tester);
    await pump(tester, BackupCard(onClose: () {}), const Size(1300, 900));
    expect(find.text('The last backup didn’t finish'), findsOneWidget);
    await tap(tester, 'See what’s wrong');
    expect(find.textContaining('is full.'), findsOneWidget);
    expect(find.text('Change account'), findsOneWidget);
    drive.error = null;
    await tap(tester, 'Try again');
    await settle(tester, () => shows('Up to date'));
    expect(find.text('Up to date'), findsOneWidget);
    await written(tester);
  });

  testWidgets('with a good copy elsewhere, one bad place isn’t the headline', (
    tester,
  ) async {
    await both(tester);
    await tester.runAsync(() async {
      final second = await CloudAccounts.shared.add(
        service: CloudService.dropbox,
        name: 'other',
      );
      addTearDown(() => CloudAccounts.shared.remove(second));
      final bad = BackupPlaces.shared.add((
        kind: PlaceKind.cloud,
        ref: second.id,
      ));
      BackupPlaces.shared.stop();
      bad.problem = PlaceProblem.full;
    });
    await pump(tester, BackupCard(onClose: () {}), const Size(820, 1180));
    expect(find.text('Your library is backed up'), findsOneWidget);
    expect(
      find.text('In 2 of 3 places. Dropbox needs a look.'),
      findsOneWidget,
    );
    await written(tester);
  });

  testWidgets('a copy of today is kept in every place, and can be deleted', (
    tester,
  ) async {
    await both(tester);
    final said = <String>[];
    await pump(
      tester,
      BackupCard(onClose: () {}, onToast: said.add),
      const Size(820, 1180),
    );
    await tap(tester, 'Keep a copy of today');
    await settle(tester, () => said.isNotEmpty);
    expect(said.single, 'Today’s copy is kept until you delete it');
    int kept(MemoryDrive d) =>
        d.files.keys.where((p) => p.endsWith('-kept.json')).length;
    expect((kept(drive), kept(here)), (1, 1));

    await tester.tap(find.text('Restore'));
    await settle(tester, () => shows('KEPT BY YOU'));
    // The latest, then the one kept.
    await tester.tap(find.byType(BackupRow).at(1));
    await tester.pump();
    expect(find.text('TAKE IT FROM'), findsOneWidget);
    // Not while a restore still takes files from there.
    final state = File('${tmp.path}/backup-restore.json')
      ..writeAsStringSync(
        jsonEncode({
          'from': whereToJson(cloud),
          'left': [
            {'p': 'scores/1.pdf', 'h': 'x', 's': 3},
          ],
        }),
      );
    await tap(tester, 'Delete this copy');
    await tap(tester, 'Delete');
    await settle(tester, () => said.length > 1);
    expect(said.last, 'The copy couldn’t be deleted everywhere');
    expect((kept(drive), kept(here)), (1, 0));

    state.deleteSync();
    await settle(tester, () => shows('KEPT BY YOU'));
    await tester.tap(find.byType(BackupRow).at(1));
    await tester.pump();
    await tap(tester, 'Delete this copy');
    await tap(tester, 'Delete');
    await settle(tester, () => said.length > 2);
    expect(said.last, 'Copy deleted');
    expect((kept(drive), kept(here)), (0, 0));
    await written(tester);
  });

  testWidgets('an empty library says why nothing is backed up', (tester) async {
    await tester.runAsync(
      () => Library.replaceWith(Library.fromJson({'scores': <Object?>[]})),
    );
    await pump(tester, BackupCard(onClose: () {}), const Size(1300, 900));
    expect(find.text('No scores to back up'), findsOneWidget);
    expect(find.text('Keep a copy of today'), findsNothing);
  });

  testWidgets('another account is looked in from Somewhere else', (
    tester,
  ) async {
    putCopy(drive, DateTime(2026, 3, 1, 12), 42);
    await pump(tester, BackupCard(onClose: () {}), const Size(820, 1180));
    await tester.tap(find.text('Restore'));
    await tester.pump();
    await tap(tester, 'Somewhere else…');
    await tap(tester, 'me@home');
    await settle(tester, () => shows('Latest'));
    await tap(tester, 'Latest');
    expect(find.textContaining('42 scores'), findsOneWidget);
    expect(find.text('Add to this library'), findsOneWidget);
  });

  Widget welcome({VoidCallback? onOpen}) => SingleChildScrollView(
    child: WelcomeRestore(
      from: cloud,
      onCancel: () {},
      onFile: () {},
      onOpen: onOpen ?? () {},
    ),
  );

  testWidgets('into an empty library: the library can be opened while its '
      'PDFs download', (tester) async {
    final count = Library.shared.scores.length;
    await tester.runAsync(() async {
      final pdf = AppStorage.file('scores/1.pdf');
      await pdf.parent.create(recursive: true);
      await pdf.writeAsString('music');
      final p = BackupPlaces.shared.add(cloud);
      await BackupPlaces.shared.save(p.id);
      pdf.deleteSync();
      await Library.replaceWith(Library.fromJson({'scores': <Object?>[]}));
    });
    var opened = 0;
    await pump(tester, welcome(onOpen: () => opened++), const Size(820, 1180));
    await settle(tester, () => shows('Backup found'));
    drive.hold = true;
    await tap(tester, 'Restore');
    await settle(tester, () => shows('Open library'));
    expect(find.text('0 of 1 files'), findsOneWidget);
    await tap(tester, 'Open library');
    expect(opened, 1);
    drive.release();
    await settle(tester, () => !LibraryRestore.shared.active);
    expect(find.text('1 of 1 files'), findsOneWidget);
    await tester.runAsync(Library.load);
    expect(Library.shared.scores, hasLength(count));
    await written(tester);
  });

  testWidgets('another backup can be chosen on a new device', (tester) async {
    for (var i = 0; i < 13; i++) {
      putCopy(drive, DateTime(2026, 1, 1 + i, 12), 100 + i);
    }
    await pump(tester, welcome(), const Size(820, 700));
    await settle(tester, () => shows('Backup found'));
    expect(find.textContaining('112 scores'), findsOneWidget);
    await tap(tester, 'Choose another backup');
    final oldest = find.text('100 scores');
    await tester.ensureVisible(oldest);
    await tester.pump();
    await tester.tap(oldest);
    await tester.pump();
    expect(find.textContaining('100 scores'), findsOneWidget);
    expect(find.textContaining('112 scores'), findsNothing);
    expect(find.text('Restore').hitTestable(), findsOneWidget);
  });

  testWidgets('a backup from while the clock was ahead isn’t the one '
      'offered', (tester) async {
    final now = DateTime.now();
    putCopy(drive, now.add(const Duration(days: 2)), 100);
    putCopy(drive, now.subtract(const Duration(days: 2)), 101);
    await pump(tester, welcome(), const Size(820, 1180));
    await settle(tester, () => shows('Backup found'));
    expect(find.textContaining('101 scores'), findsOneWidget);
  });

  testWidgets('a cloud without a backup says so', (tester) async {
    await pump(tester, welcome(), const Size(820, 1180));
    await settle(tester, () => shows('No backup here'));
    expect(find.text('No backup here'), findsOneWidget);
    await tap(tester, 'Look in another account');
    expect(find.text('Where is your backup?'), findsOneWidget);
  });

  testWidgets('the prompt comes with the fourth score, once', (tester) async {
    Future<void> scores(int n) async {
      final all = Library.sample().toJson();
      await tester.runAsync(
        () => Library.replaceWith(
          Library.fromJson({
            ...all,
            'scores': (all['scores']! as List).take(n).toList(),
            'setlists': <Object?>[],
          }),
        ),
      );
    }

    var opened = 0;
    Future<void> show() => pump(
      tester,
      Center(
        child: BackupNotice(key: UniqueKey(), onSetUp: () => opened++),
      ),
      const Size(820, 1180),
    );
    await scores(3);
    await show();
    expect(find.textContaining('only on this device'), findsNothing);
    await scores(4);
    await show();
    expect(find.text('Your 4 scores are only on this device'), findsOneWidget);
    await tester.tap(find.text('Not now'));
    await tester.pump();
    expect(find.textContaining('only on this device'), findsNothing);
    expect(opened, 0);
    await written(tester);
    // Still answered after a restart.
    BackupPlaces.shared
      ..reset()
      ..load();
    await show();
    expect(find.textContaining('only on this device'), findsNothing);
  });
}
