import 'dart:convert';
import 'dart:io';

import 'package:encore_sheets/core/storage/app_storage.dart';
import 'package:encore_sheets/core/storage/auto_backup.dart';
import 'package:encore_sheets/core/storage/disk_space.dart';
import 'package:encore_sheets/core/theme/encore_colors.dart';
import 'package:encore_sheets/core/widgets/sidebar_backup_status.dart';
import 'package:encore_sheets/core/widgets/sidebar_parts.dart';
import 'package:encore_sheets/features/backup/backup_card.dart';
import 'package:encore_sheets/features/backup/cloud/cloud_backup.dart';
import 'package:encore_sheets/features/backup/cloud/widgets/cloud_sidebar_status.dart';
import 'package:encore_sheets/features/backup/widgets/local_backup_view.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/localized_app.dart';

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);
  setUp(() => AutoBackup.shared.reset());
  tearDown(() => AutoBackup.shared.reset());

  Future<void> pump(WidgetTester tester, {VoidCallback? onBackup}) async {
    await tester.pumpWidget(
      LocalizedApp(
        home: Scaffold(
          body: SizedBox(
            width: 300,
            child: SidebarFooter(
              onSettings: () {},
              onSupport: () {},
              backup: BackupSidebarStatus(onTap: onBackup),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('no backup status while automatic backups are off', (
    tester,
  ) async {
    AutoBackup.shared.on = false;
    await pump(tester);
    expect(find.byType(SidebarBackupStatus), findsNothing);
    expect(find.text('Settings'), findsOneWidget);
  });

  testWidgets('after Not now, one quiet line opens Backup', (tester) async {
    addTearDown(CloudBackup.shared.reset);
    AutoBackup.shared.on = false;
    var opened = 0;
    await pump(tester, onBackup: () => opened++);
    expect(find.text('No cloud backup yet'), findsNothing);
    CloudBackup.shared.answerPrompt();
    await tester.pumpAndSettle();
    await tester.tap(find.text('No cloud backup yet'));
    expect(opened, 1);
    // Backup files on this device have a line of their own.
    AutoBackup.shared.on = true;
    await tester.pumpAndSettle();
    expect(find.text('No cloud backup yet'), findsNothing);
  });

  testWidgets('shows the backup status once automatic backups are on, '
      'and tapping it opens Backup', (tester) async {
    var opened = 0;
    await pump(tester, onBackup: () => opened++);
    AutoBackup.shared.on = true;
    await tester.pumpAndSettle();
    expect(find.text('No backup yet'), findsOneWidget);
    await tester.tap(find.byType(SidebarBackupStatus));
    expect(opened, 1);
    AutoBackup.shared.on = false;
    await tester.pumpAndSettle();
    expect(find.byType(SidebarBackupStatus), findsNothing);
  });

  group('backup files', () {
    late Directory tmp;

    setUp(() async {
      tmp = await Directory.systemTemp.createTemp('sidebar');
      await AppStorage.locate(dir: tmp);
    });

    tearDown(() async {
      AppStorage.reset();
      DiskSpace.fake = null;
      await tmp.delete(recursive: true);
    });

    void made({String? folder}) {
      final at = DateTime.now().subtract(const Duration(hours: 2));
      File('${tmp.path}/backups.json').writeAsStringSync(
        jsonEncode({'lastAutomatic': at.toIso8601String(), 'folder': ?folder}),
      );
      AutoBackup.shared.load();
    }

    Color color(WidgetTester tester) =>
        tester.widget<SidebarStatusRow>(find.byType(SidebarStatusRow)).color;

    testWidgets('are on this device only, in gray, and lead to cloud backup', (
      tester,
    ) async {
      made();
      var opened = 0;
      await pump(tester, onBackup: () => opened++);
      final line = find.textContaining('Backed up on this device only · ');
      expect(line, findsOneWidget);
      expect(color(tester), EncoreColors.textTertiary);
      await tester.tap(line);
      expect(opened, 1);
      // What it opens: the services to back up to.
      await tester.pumpWidget(
        LocalizedApp(
          home: Scaffold(body: BackupCard(onClose: () {})),
        ),
      );
      await tester.pump();
      expect(find.text('Back up to your cloud'), findsOneWidget);
    });

    testWidgets('in a folder of the user’s own, no claim is made of where', (
      tester,
    ) async {
      made(folder: r'\\nas\music');
      await pump(tester);
      expect(
        find.textContaining('Backed up to your folder · '),
        findsOneWidget,
      );
      expect(find.textContaining('this device'), findsNothing);
      expect(color(tester), EncoreColors.textTertiary);
    });

    for (final (platform, own, says) in [
      (TargetPlatform.android, false, true),
      (TargetPlatform.android, true, false),
      (TargetPlatform.windows, false, false),
    ]) {
      testWidgets('uninstalling is mentioned on $platform, own folder $own: '
          '$says', (tester) async {
        debugDefaultTargetPlatformOverride = platform;
        made(folder: own ? '${tmp.path}/mine' : null);
        await tester.pumpWidget(
          LocalizedApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: LocalBackupView(
                  auto: AutoBackup.shared,
                  wide: false,
                  bytes: 1,
                  onBusy: (_) {},
                ),
              ),
            ),
          ),
        );
        await tester.pump();
        expect(
          find.textContaining('Uninstalling Encore deletes them too'),
          says ? findsOneWidget : findsNothing,
        );
        expect(
          find.textContaining('lost if this device is lost'),
          own ? findsNothing : findsOneWidget,
        );
        debugDefaultTargetPlatformOverride = null;
      });
    }
  });
}
