import 'package:encore_sheets/core/library/library.dart';
import 'package:encore_sheets/core/storage/secret_store.dart';
import 'package:encore_sheets/core/theme/encore_colors.dart';
import 'package:encore_sheets/core/widgets/sidebar_parts.dart';
import 'package:encore_sheets/features/backup/backup_card.dart';
import 'package:encore_sheets/features/backup/places/backup_places.dart';
import 'package:encore_sheets/features/backup/widgets/backup_sidebar_status.dart';
import 'package:encore_sheets/features/import/cloud/cloud_accounts.dart';
import 'package:encore_sheets/features/import/cloud/cloud_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/localized_app.dart';

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);
  late CloudAccount account;

  setUp(() async {
    SecretStore.fake = {};
    account = await CloudAccounts.shared.add(
      service: CloudService.dropbox,
      name: 'me',
    );
    BackupPlaces.shared = BackupPlaces();
  });
  tearDown(() async {
    BackupPlaces.shared = BackupPlaces();
    await CloudAccounts.shared.remove(account);
    SecretStore.fake = null;
  });

  var opened = 0;
  Future<void> pump(WidgetTester tester) async {
    opened = 0;
    await tester.pumpWidget(
      LocalizedApp(
        home: Scaffold(
          body: SizedBox(
            width: 300,
            child: SidebarFooter(
              onSettings: () {},
              onSupport: () {},
              backup: BackupSidebarStatus(
                key: UniqueKey(),
                onTap: () => opened++,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  /// Dropbox among the places (nothing is written: there's no library
  /// folder), as [f] says it stands.
  void cloud(void Function(BackupPlace p) f) {
    final p = BackupPlaces.shared.add((kind: PlaceKind.cloud, ref: account.id));
    BackupPlaces.shared.stop();
    f(p);
  }

  void here(DateTime? last) => BackupPlaces.shared.byId('device')!.last = last;

  Color color(WidgetTester tester) =>
      tester.widget<SidebarStatusRow>(find.byType(SidebarStatusRow)).color;

  testWidgets('before the first backup, then on this device only', (
    tester,
  ) async {
    await pump(tester);
    expect(find.text('No backup yet'), findsOneWidget);
    here(DateTime.now());
    await pump(tester);
    expect(find.text('Backed up on this device only'), findsOneWidget);
    expect(color(tester), EncoreColors.amber);
    await tester.tap(find.byType(SidebarStatusRow));
    expect(opened, 1);
  });

  testWidgets('one line however many places', (tester) async {
    here(DateTime.now());
    cloud((p) => p.last = DateTime.now());
    await pump(tester);
    expect(find.text('Backed up in 2 places'), findsOneWidget);
    expect(color(tester), EncoreColors.emerald);
  });

  testWidgets('a place with a problem is named, and Backup opens at it', (
    tester,
  ) async {
    here(DateTime.now());
    cloud(
      (p) => p
        ..last = DateTime.now().subtract(const Duration(days: 9))
        ..problem = PlaceProblem.full,
    );
    await pump(tester);
    expect(find.text('Dropbox is full'), findsOneWidget);
    expect(find.text('Not backed up there for 9 days'), findsOneWidget);
    expect(color(tester), EncoreColors.rose);
    await tester.tap(find.byType(SidebarStatusRow));
    expect(opened, 1);
    await tester.pumpWidget(
      LocalizedApp(
        home: Scaffold(body: BackupCard(onClose: () {})),
      ),
    );
    await tester.pump();
    expect(find.text('Dropbox'), findsOneWidget);
    expect(find.text('Schedule'), findsOneWidget);
  });

  testWidgets('waiting for Wi-Fi is no alarm', (tester) async {
    here(DateTime.now());
    cloud(
      (p) => p
        ..last = DateTime.now()
        ..problem = PlaceProblem.needsWifi,
    );
    await pump(tester);
    expect(find.textContaining('waiting for Wi'), findsOneWidget);
    expect(color(tester), EncoreColors.amber);
  });

  testWidgets('no place at all is an alarm', (tester) async {
    BackupPlaces.shared.remove('device');
    await pump(tester);
    expect(find.text('Not backed up'), findsOneWidget);
    expect(color(tester), EncoreColors.rose);
  });

  testWidgets('an empty library has nothing to back up', (tester) async {
    Library.shared = Library.fromJson({'scores': <Object?>[]});
    addTearDown(() => Library.shared = Library.sample());
    await pump(tester);
    expect(find.text('No scores to back up'), findsOneWidget);
  });
}
