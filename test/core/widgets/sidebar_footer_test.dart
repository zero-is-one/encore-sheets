import 'package:encore_sheets/core/l10n/l10n.dart';
import 'package:encore_sheets/core/library/library.dart';
import 'package:encore_sheets/core/storage/secret_store.dart';
import 'package:encore_sheets/core/theme/encore_colors.dart';
import 'package:encore_sheets/core/widgets/sidebar_parts.dart';
import 'package:encore_sheets/features/backup/backup_card.dart';
import 'package:encore_sheets/features/backup/backup_labels.dart';
import 'package:encore_sheets/features/backup/places/backup_places.dart';
import 'package:encore_sheets/features/backup/widgets/backup_menu_parts.dart';
import 'package:encore_sheets/features/backup/widgets/backup_sidebar_status.dart';
import 'package:encore_sheets/features/import/cloud/cloud_accounts.dart';
import 'package:encore_sheets/features/import/cloud/cloud_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/localized_app.dart';

void main() {
  setUpAll(initializeDateFormatting);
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
  Future<void> pump(WidgetTester tester, {bool locked = false}) async {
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
                locked: locked,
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

  final line = find.byType(BackupMenuLine);
  final card = find.byType(BackupMenuCard);
  bool alert(WidgetTester tester) => tester.widget<BackupMenuCard>(card).alert;

  Future<void> openBackup(WidgetTester tester) async {
    await tester.pumpWidget(
      LocalizedApp(
        home: Scaffold(body: BackupCard(onClose: () {})),
      ),
    );
    await tester.pump();
  }

  testWidgets('only on this device: Add a remote backup opens Backup there', (
    tester,
  ) async {
    here(DateTime.now());
    await pump(tester);
    expect(find.text('Backup only on this device'), findsOneWidget);
    expect(alert(tester), isFalse);
    await tester.tap(find.text('Add a remote backup'));
    expect(opened, 1);
    await openBackup(tester);
    expect(find.text('IN THE CLOUD'), findsOneWidget);
  });

  testWidgets('up to date is one quiet line', (tester) async {
    here(DateTime.now());
    cloud((p) => p.last = DateTime.now().subtract(const Duration(minutes: 2)));
    await pump(tester);
    expect(find.text('Backed up · 2 min ago'), findsOneWidget);
    expect(tester.widget<BackupMenuLine>(line).color, EncoreColors.emerald);
    expect(card, findsNothing);
  });

  testWidgets('an old backup with nothing new in it is no worry', (
    tester,
  ) async {
    cloud(
      (p) => p
        ..last = DateTime.now().subtract(const Duration(days: 9))
        ..changed = false,
    );
    await pump(tester);
    expect(find.text('Everything is backed up'), findsOneWidget);
  });

  testWidgets('a backup made by hand says when, quietly', (tester) async {
    here(DateTime.now());
    cloud(
      (p) => p
        ..manual = true
        ..last = DateTime.now().subtract(const Duration(days: 3)),
    );
    await pump(tester);
    expect(find.text('Last backup: 3 days ago'), findsOneWidget);
    expect(card, findsNothing);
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
    expect(find.text('Not backed up for 9 days'), findsOneWidget);
    expect(alert(tester), isTrue);
    await tester.tap(find.text('See what to do'));
    expect(opened, 1);
    await openBackup(tester);
    expect(find.text('Dropbox'), findsOneWidget);
    expect(find.text('Schedule'), findsOneWidget);
  });

  testWidgets('signed out: the button signs in, unless Backup is locked', (
    tester,
  ) async {
    cloud((p) => p.last = DateTime.now());
    CloudAccounts.shared.setSignedOut(account.id, true);
    await pump(tester, locked: true);
    expect(find.text('Signed out of Dropbox'), findsOneWidget);
    await tester.tap(find.text('Sign in again'));
    expect(opened, 1);
  });

  testWidgets('one good place makes a problem elsewhere amber', (tester) async {
    cloud((p) => p.last = DateTime.now());
    BackupPlaces.shared.add((kind: PlaceKind.folder, ref: '/usb/music'))
      ..last = DateTime.now()
      ..problem = PlaceProblem.failed;
    BackupPlaces.shared.stop();
    await pump(tester);
    expect(find.text('Backed up in Dropbox'), findsOneWidget);
    expect(find.textContaining('Couldn’t back up to'), findsOneWidget);
    expect(find.text('Try again'), findsOneWidget);
    expect(alert(tester), isFalse);
  });

  testWidgets('waiting stays quiet, and says how far the backup goes', (
    tester,
  ) async {
    here(DateTime.now());
    late BackupPlace place;
    cloud(
      (p) => place = p
        ..last = DateTime.now()
        ..problem = PlaceProblem.needsWifi,
    );
    await pump(tester);
    expect(
      find.textContaining(RegExp(r'^Backed up until \d\d:\d\d · no Wi')),
      findsOneWidget,
    );
    place.problem = PlaceProblem.offline;
    await pump(tester);
    expect(find.textContaining('· offline'), findsOneWidget);
    place.last = null;
    await pump(tester);
    expect(find.text('No backup yet · offline'), findsOneWidget);
    place.paused = true;
    await pump(tester);
    expect(find.text('First backup paused'), findsOneWidget);
    expect(card, findsNothing);
  });

  testWidgets('missing files are a quiet line', (tester) async {
    cloud(
      (p) => p
        ..last = DateTime.now()
        ..skipped = 2,
    );
    await pump(tester);
    expect(find.text('Backed up, 2 files missing'), findsOneWidget);
    expect(line, findsOneWidget);
  });

  testWidgets('no place at all is an alarm', (tester) async {
    BackupPlaces.shared.remove('device');
    await pump(tester);
    expect(find.text('Not backed up'), findsOneWidget);
    expect(alert(tester), isTrue);
  });

  test('how far a backup goes', () {
    final l10n = lookupAppLocalizations(const Locale('en'));
    final now = DateTime(2026, 12, 17, 15);
    String until(DateTime t) => backupUntil(l10n, t, now: now);
    expect(until(DateTime(2026, 12, 17, 14, 5)), 'Backed up until 14:05');
    expect(
      until(DateTime(2026, 12, 16, 18, 40)),
      'Backed up until yesterday, 18:40',
    );
    expect(
      until(DateTime(2026, 12, 10, 9, 5)),
      'Backed up until 12/10/2026, 09:05',
    );
  });

  testWidgets('an empty library has nothing to back up', (tester) async {
    Library.shared = Library.fromJson({'scores': <Object?>[]});
    addTearDown(() => Library.shared = Library.sample());
    await pump(tester);
    expect(find.text('No scores to back up'), findsOneWidget);
  });
}
