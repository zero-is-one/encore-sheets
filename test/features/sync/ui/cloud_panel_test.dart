import 'package:encore_sheets/core/storage/secret_store.dart';
import 'package:encore_sheets/core/widgets/encore_widgets.dart';
import 'package:encore_sheets/features/import/cloud/cloud_accounts.dart';
import 'package:encore_sheets/features/import/cloud/cloud_service.dart';
import 'package:encore_sheets/features/sync/run/sync_session.dart';
import 'package:encore_sheets/features/sync/ui/cloud_panel.dart';
import 'package:encore_sheets/features/sync/ui/sync_prefs.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../../../helpers/localized_app.dart';

void main() {
  testWidgets('the folder can’t be changed while a sync runs', (tester) async {
    GoogleFonts.config.allowRuntimeFetching = false;
    SecretStore.fake = {};
    final account = await CloudAccounts.shared.add(
      service: CloudService.webDav,
      name: 'me',
    );
    addTearDown(() async {
      SyncSession.running.value = false;
      await CloudAccounts.shared.remove(account);
      SecretStore.fake = null;
    });
    final prefs = SyncPrefs.load()
      ..folder = FolderChoice(account: account.id, path: 'Music');
    Future<VoidCallback?> change() async {
      await tester.pumpWidget(
        LocalizedApp(home: Scaffold(body: CloudPanel(prefs: prefs))),
      );
      await tester.pump();
      return tester
          .widget<SoftButton>(find.widgetWithText(SoftButton, 'Change folder'))
          .onTap;
    }

    expect(await change(), isNotNull);
    SyncSession.running.value = true;
    expect(await change(), isNull);
    await tester.pumpWidget(const SizedBox());
  });
}
