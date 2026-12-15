import 'package:encore_sheets/core/storage/auto_backup.dart';
import 'package:encore_sheets/core/widgets/sidebar_backup_status.dart';
import 'package:encore_sheets/core/widgets/sidebar_parts.dart';
import 'package:encore_sheets/features/backup/cloud/cloud_backup.dart';
import 'package:encore_sheets/features/backup/cloud/widgets/cloud_sidebar_status.dart';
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
}
