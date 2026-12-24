import 'dart:io';

import 'package:encore_sheets/core/library/library.dart';
import 'package:encore_sheets/core/models/score.dart';
import 'package:encore_sheets/core/storage/app_storage.dart';
import 'package:encore_sheets/core/storage/secret_store.dart';
import 'package:encore_sheets/features/backup/backup_nav.dart';
import 'package:encore_sheets/features/backup/pages/add_place_page.dart';
import 'package:encore_sheets/features/backup/pages/place_page.dart';
import 'package:encore_sheets/features/backup/places/backup_places.dart';
import 'package:encore_sheets/features/backup/places/copy_groups.dart';
import 'package:encore_sheets/features/backup/places/place_drives.dart';
import 'package:encore_sheets/features/backup/widgets/service_list.dart';
import 'package:encore_sheets/features/import/cloud/cloud_accounts.dart';
import 'package:encore_sheets/features/import/cloud/cloud_service.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../../../helpers/localized_app.dart';
import '../places/memory_drive.dart';

/// What the pages ask of the card.
class _Nav implements BackupNav {
  @override
  final finder = CopyFinder(BackupPlaces.shared);
  String? told;
  BackupStep? opened;

  @override
  void toast(String message) => told = message;

  @override
  void push(BackupStep step) => opened = step;

  @override
  Object? noSuchMethod(Invocation invocation) => null;
}

/// Two places that would save to one folder: each would clear the older
/// copies the other keeps.
void main() {
  late Directory tmp;
  late MemoryDrive drive;
  late BackupPlaces places;
  late _Nav nav;

  setUp(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    GoogleFonts.config.allowRuntimeFetching = false;
    tmp = await Directory.systemTemp.createTemp('encore_place_taken');
    SecretStore.fake = {};
    await AppStorage.init(dir: tmp);
    await Library.load();
    Library.shared.add(const Score(id: 1, title: 'One'));
    drive = MemoryDrive();
    places = BackupPlaces.shared = BackupPlaces(
      open: (_) async => drive,
      metered: () async => false,
    );
    nav = _Nav();
    PlaceDrives.debugDeviceFolder = Directory('${tmp.path}/here');
  });

  tearDown(() async {
    nav.finder.dispose();
    PlaceDrives.debugDeviceFolder = null;
    places.reset();
    await places.settled();
    BackupPlaces.shared = BackupPlaces();
    await Library.close();
    AppStorage.reset();
    Library.shared = Library.sample();
    SecretStore.fake = null;
    for (var i = 0; tmp.existsSync() && i < 20; i++) {
      try {
        await tmp.delete(recursive: true);
      } on FileSystemException {
        await Future<void>.delayed(const Duration(milliseconds: 50));
      }
    }
  });

  Future<void> show(WidgetTester tester, Widget page) => tester.pumpWidget(
    LocalizedApp(
      home: Scaffold(body: SingleChildScrollView(child: page)),
    ),
  );

  BackupPlace add(BackupWhere where) {
    final p = places.add(where);
    // Nothing saved yet.
    places.stop();
    return p;
  }

  testWidgets(
    'a folder another place saves to isn’t added, or chosen for a place',
    (tester) async {
      tester.view.physicalSize = const Size(800, 1600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      add((kind: PlaceKind.folder, ref: tmp.path));
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('plugins.flutter.io/file_selector'),
        (_) async => tmp.path.toUpperCase(),
      );
      await show(tester, AddPlacePage(nav: nav));
      await tester.tap(find.text('USB or network folder'));
      await tester.pumpAndSettle();
      expect(nav.told, contains('already saves there'));
      expect(places.places, hasLength(2));

      nav.told = null;
      await show(tester, PlacePage(nav: nav, id: 'device'));
      await tester.pump();
      await tester.tap(find.text('Save to'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(nav.told, contains('already saves there'));
      expect(places.byId('device')!.where.ref, isEmpty);
    },
    skip: !Platform.isWindows,
  );

  testWidgets('an account another place saves to isn’t taken for a place', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    late CloudAccount one;
    late CloudAccount two;
    await tester.runAsync(() async {
      one = await CloudAccounts.shared.add(
        service: CloudService.webDav,
        name: 'one',
      );
      two = await CloudAccounts.shared.add(
        service: CloudService.webDav,
        name: 'two',
      );
    });
    addTearDown(() async {
      await CloudAccounts.shared.remove(one);
      await CloudAccounts.shared.remove(two);
    });
    add((kind: PlaceKind.cloud, ref: one.id));
    final second = add((kind: PlaceKind.cloud, ref: two.id));
    await show(tester, PlacePage(nav: nav, id: second.id));
    await tester.tap(find.text('Change account'));
    await show(tester, nav.opened!.page);
    // Signing in with it gives the account that's there.
    tester.widget<ServiceList>(find.byType(ServiceList)).onAccount(one);
    await tester.pumpAndSettle();
    expect(nav.told, contains('one'));
    expect(places.byId(second.id)!.where.ref, two.id);
  });

  test('ones that share a folder already leave each other’s copies', () async {
    places.change('device', (p) {
      p
        ..manual = true
        ..where = (kind: PlaceKind.device, ref: tmp.path)
        ..keep = 5;
    });
    final other = add((kind: PlaceKind.folder, ref: tmp.path));
    places.change(other.id, (p) {
      p
        ..manual = true
        ..keep = 1;
    });
    for (var i = 2; i < 6; i++) {
      Library.shared.add(Score(id: i, title: 'Score $i'));
      expect(await places.save('device'), isTrue);
    }
    Library.shared.add(const Score(id: 6, title: 'Score 6'));
    expect(await places.save(other.id), isTrue);
    final folder = await places.openFolder(other.where);
    expect(await folder.list(), hasLength(5));
  });
}
