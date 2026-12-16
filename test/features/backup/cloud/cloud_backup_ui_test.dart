import 'dart:convert';
import 'dart:io';

import 'package:encore_sheets/core/library/library.dart';
import 'package:encore_sheets/core/storage/app_storage.dart';
import 'package:encore_sheets/core/storage/auto_backup.dart';
import 'package:encore_sheets/core/storage/secret_store.dart';
import 'package:encore_sheets/features/backup/backup_card.dart';
import 'package:encore_sheets/features/backup/cloud/cloud_backup.dart';
import 'package:encore_sheets/features/backup/cloud/cloud_backup_folder.dart';
import 'package:encore_sheets/features/backup/cloud/cloud_restore.dart';
import 'package:encore_sheets/features/backup/cloud/widgets/backup_notice.dart';
import 'package:encore_sheets/features/backup/cloud/widgets/cloud_restore_flow.dart';
import 'package:encore_sheets/features/backup/cloud/widgets/cloud_sidebar_status.dart';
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
  late CloudAccount account;

  setUp(() async {
    GoogleFonts.config.allowRuntimeFetching = false;
    tmp = await Directory.systemTemp.createTemp('encore_cloud_ui');
    SecretStore.fake = {};
    await AppStorage.init(dir: tmp);
    await Library.load();
    await Library.replaceWith(Library.sample());
    AutoBackup.shared.reset();
    drive = MemoryDrive();
    account = await CloudAccounts.shared.add(
      service: CloudService.webDav,
      name: 'me@home',
    );
    CloudBackup.shared = CloudBackup(
      open: (_) async => drive,
      metered: () async => false,
    );
    CloudRestore.shared = CloudRestore();
  });

  tearDown(() async {
    CloudRestore.shared.reset();
    CloudBackup.shared = CloudBackup();
    CloudRestore.shared = CloudRestore();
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

  for (final size in const [Size(1300, 900), Size(820, 1180), Size(420, 700)]) {
    testWidgets('choosing a service is the whole setup, at $size', (
      tester,
    ) async {
      await pump(tester, BackupCard(onClose: () {}), size);
      expect(find.text('Back up to your cloud'), findsOneWidget);
      expect(find.text('INCLUDE'), findsNothing);

      await tester.ensureVisible(find.text('me@home'));
      await tester.tap(find.text('me@home'));
      await tester.pump();
      await settle(tester, () => CloudBackup.shared.last != null);
      await settle(tester, () => !CloudBackup.shared.running);
      expect(find.text('Your library is backed up'), findsOneWidget);
      expect(find.text('INCLUDE'), findsOneWidget);
      expect(CloudBackup.shared.on, isTrue);
      expect(CloudBackup.shared.prompted, isTrue);
      expect(tester.takeException(), isNull);
      // Documents are written a moment after they change.
      await tester.pump(const Duration(seconds: 1));
    });
  }

  testWidgets('a full drive says so, in Backup and in the Tools menu', (
    tester,
  ) async {
    CloudBackup.shared.use(account);
    drive.error = const DriveError(DriveProblem.full);
    await tester.runAsync(CloudBackup.shared.run);
    await pump(
      tester,
      SizedBox(
        width: 280,
        child: Align(child: BackupSidebarStatus(onTap: () {})),
      ),
      const Size(800, 600),
    );
    expect(find.textContaining('is full · Tap to fix'), findsOneWidget);

    await pump(tester, BackupCard(onClose: () {}), const Size(1300, 900));
    expect(find.text('The last backup didn’t finish'), findsOneWidget);
    expect(find.text('Change account'), findsOneWidget);

    drive.error = null;
    await tester.tap(find.text('Try again'));
    await settle(tester, () => CloudBackup.shared.last != null);
    await settle(tester, () => !CloudBackup.shared.running);
    expect(find.text('Your library is backed up'), findsOneWidget);
    await tester.pump(const Duration(seconds: 1));
  });

  /// The app started again, with [change] made to what it had saved.
  void restart(Map<String, Object?> change) {
    final f = File('${tmp.path}/cloud-backup.json');
    final saved = (jsonDecode(f.readAsStringSync()) as Map)
        .cast<String, Object?>();
    f.writeAsStringSync(jsonEncode({...saved, ...change}));
    CloudBackup.shared
      ..reset()
      ..load();
  }

  Future<void> pumpSidebar(WidgetTester tester) => pump(
    tester,
    SizedBox(
      width: 280,
      child: Align(
        child: BackupSidebarStatus(key: UniqueKey(), onTap: () {}),
      ),
    ),
    const Size(800, 600),
  );

  testWidgets('a late backup says for how long, and why', (tester) async {
    CloudBackup.shared = CloudBackup(
      open: (_) async => drive,
      metered: () async => true,
    )..use(account);
    final last = DateTime.now().subtract(const Duration(days: 9));
    restart({'last': last.toIso8601String()});
    // Just opened: no warning yet.
    await pumpSidebar(tester);
    expect(find.textContaining('Backed up'), findsOneWidget);
    expect(find.textContaining('Not backed up'), findsNothing);

    await tester.runAsync(CloudBackup.shared.runIfDue);
    await pumpSidebar(tester);
    expect(find.text('Not backed up for 9 days'), findsOneWidget);
    expect(find.textContaining('Waiting for Wi'), findsOneWidget);
    await pump(tester, BackupCard(onClose: () {}), const Size(1300, 900));
    expect(find.text('Not backed up for 9 days'), findsOneWidget);
    expect(find.text('Try again'), findsOneWidget);
  });

  testWidgets('files left out are said in Backup and in the Tools menu', (
    tester,
  ) async {
    CloudBackup.shared.use(account);
    restart({'last': DateTime.now().toIso8601String(), 'lastSkipped': 2});
    await pumpSidebar(tester);
    expect(find.text('2 files couldn’t be read'), findsOneWidget);
    await pump(tester, BackupCard(onClose: () {}), const Size(420, 700));
    expect(find.text('Backed up, 2 files couldn’t be read'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('an empty library has no Back up now, and says why', (
    tester,
  ) async {
    CloudBackup.shared.use(account);
    restart({'last': DateTime(2026).toIso8601String()});
    await tester.runAsync(
      () => Library.replaceWith(Library.fromJson({'scores': <Object?>[]})),
    );
    await pumpSidebar(tester);
    expect(find.text('No scores to back up'), findsOneWidget);
    await pump(tester, BackupCard(onClose: () {}), const Size(1300, 900));
    expect(find.text('No scores to back up'), findsOneWidget);
    expect(find.textContaining('are kept'), findsOneWidget);
    expect(find.text('Back up now'), findsNothing);
  });

  testWidgets('with many backups, the one chosen has Restore right under it', (
    tester,
  ) async {
    for (var i = 0; i < 13; i++) {
      final b = CloudBackupInfo(
        deviceId: 'a',
        deviceName: 'Studio',
        made: DateTime(2026, 1, 1 + i, 12),
        scores: 100 + i,
        setlists: 0,
        files: const [],
      );
      drive.files[CloudBackupFolder.backupAt('a', b.made)] = (
        bytes: b.encode(),
        at: b.made,
      );
    }
    CloudBackup.shared.use(account);
    await pump(tester, BackupCard(onClose: () {}), const Size(820, 700));
    await tester.ensureVisible(find.text('Restore a backup…'));
    await tester.tap(find.text('Restore a backup…'));
    await settle(tester, () => shows('Backup found'));
    expect(find.textContaining('112 scores'), findsOneWidget);
    await tester.tap(find.text('Choose another backup'));
    await tester.pump();
    final oldest = find.textContaining('100 scores');
    await tester.ensureVisible(oldest);
    await tester.tap(oldest);
    await tester.pump();
    expect(oldest, findsOneWidget);
    expect(find.textContaining('112 scores'), findsNothing);
    expect(find.text('Restore').hitTestable(), findsOneWidget);
  });

  testWidgets('restoring over a library asks first', (tester) async {
    CloudBackup.shared.use(account);
    await tester.runAsync(CloudBackup.shared.run);
    await pump(tester, BackupCard(onClose: () {}), const Size(1300, 900));
    await tester.tap(find.text('Restore a backup…'));
    await settle(tester, () => shows('Backup found'));
    await tester.tap(find.text('Restore'));
    await tester.pump();
    expect(find.textContaining('This replaces the library'), findsOneWidget);
    expect(CloudRestore.shared.starting, isFalse);
    await tester.tap(find.text('Cancel'));
    await tester.pump();
    expect(find.textContaining('This replaces the library'), findsNothing);
  });

  testWidgets('into an empty library: the library can be opened while its '
      'PDFs download', (tester) async {
    final count = Library.shared.scores.length;
    await tester.runAsync(() async {
      final pdf = AppStorage.file('scores/1.pdf');
      await pdf.parent.create(recursive: true);
      await pdf.writeAsString('music');
      CloudBackup.shared.use(account);
      await CloudBackup.shared.run();
      pdf.deleteSync();
      await Library.replaceWith(Library.fromJson({'scores': <Object?>[]}));
    });
    var opened = 0;
    await pump(
      tester,
      SingleChildScrollView(
        child: CloudRestoreFlow(
          from: account,
          onCancel: () {},
          onFile: () {},
          onOpen: () => opened++,
        ),
      ),
      const Size(820, 1180),
    );
    await settle(tester, () => shows('Backup found'));
    drive.hold = true;
    await tester.tap(find.text('Restore'));
    await settle(tester, () => shows('Open library'));
    expect(find.text('0 of 1 files'), findsOneWidget);
    await tester.tap(find.text('Open library'));
    expect(opened, 1);
    drive.release();
    await settle(tester, () => !CloudRestore.shared.active);
    expect(find.text('1 of 1 files'), findsOneWidget);
    await tester.runAsync(Library.load);
    expect(Library.shared.scores, hasLength(count));
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('a cloud without a backup says so', (tester) async {
    await pump(
      tester,
      SingleChildScrollView(
        child: CloudRestoreFlow(
          from: account,
          onCancel: () {},
          onFile: () {},
          onOpen: () {},
        ),
      ),
      const Size(820, 1180),
    );
    await settle(tester, () => shows('No backup here'));
    expect(find.text('No backup here'), findsOneWidget);
    await tester.tap(find.text('Look in another account'));
    await tester.pump();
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
    // Still answered after a restart.
    CloudBackup.shared
      ..reset()
      ..load();
    await show();
    expect(find.textContaining('only on this device'), findsNothing);
  });
}
