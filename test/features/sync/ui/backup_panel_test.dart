import 'package:encore_sheets/features/sync/model/sync_options.dart';
import 'package:encore_sheets/features/sync/ui/backup_panel.dart';
import 'package:encore_sheets/features/sync/ui/sync_card.dart';
import 'package:encore_sheets/features/sync/ui/sync_prefs.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../../../helpers/localized_app.dart';

void main() {
  setUp(() => GoogleFonts.config.allowRuntimeFetching = false);

  testWidgets('Merge from a backup points to Backup › Restore', (tester) async {
    var opened = 0;
    await tester.pumpWidget(
      LocalizedApp(
        home: Scaffold(
          body: BackupPanel(prefs: SyncPrefs.load(), onReplace: () => opened++),
        ),
      ),
    );
    await tester.pump();
    expect(find.text('Merge from a backup'), findsOneWidget);
    await tester.tap(
      find.text('To replace the whole library instead, use Backup › Restore'),
    );
    expect(opened, 1);
  });

  test('showMerge opens Sync at Merge from a backup', () {
    final prefs = SyncPrefs.load()..mode = SyncMode.device;
    SyncCard.showMerge(prefs);
    expect(prefs.mode, SyncMode.backup);
  });
}
