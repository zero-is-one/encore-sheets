import 'package:encore_sheets/core/device_id.dart';
import 'package:encore_sheets/features/backup/backup_nav.dart';
import 'package:encore_sheets/features/backup/pages/place_page.dart';
import 'package:encore_sheets/features/backup/places/backup_folder.dart';
import 'package:encore_sheets/features/backup/places/backup_places.dart';
import 'package:encore_sheets/features/backup/places/copy_groups.dart';
import 'package:encore_sheets/features/sync/cloud/sync_drive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../../../helpers/localized_app.dart';
import '../places/memory_drive.dart';

/// What the page asks of the card.
class _Nav implements BackupNav {
  @override
  final finder = CopyFinder(BackupPlaces.shared);
  BackupStep? opened;

  @override
  void push(BackupStep step) => opened = step;

  @override
  Object? noSuchMethod(Invocation invocation) => null;
}

/// What a place's page says of the backups there.
void main() {
  testWidgets('a place that can’t be read never says it has no backups', (
    tester,
  ) async {
    GoogleFonts.config.allowRuntimeFetching = false;
    tester.view.physicalSize = const Size(820, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final drive = MemoryDrive();
    final places = BackupPlaces.shared = BackupPlaces(open: (_) async => drive);
    addTearDown(() => BackupPlaces.shared = BackupPlaces());
    final folder = BackupFolder(drive);
    await folder.open();
    await folder.add(
      BackupCopy(
        deviceId: DeviceId.current,
        deviceName: 'Here',
        made: DateTime(2026),
        scores: 1,
        setlists: 0,
        files: const [],
      ),
    );
    final nav = _Nav();
    addTearDown(nav.finder.dispose);
    final place = places.places.single;

    Future<void> show(Widget page) => tester.pumpWidget(
      LocalizedApp(
        home: Scaffold(body: SingleChildScrollView(child: page)),
      ),
    );
    final unread = find.text('Backups in This device couldn’t be listed');
    final page = PlacePage(nav: nav, id: place.id);

    drive.error = const DriveError(DriveProblem.auth);
    final looking = nav.finder.lookIn(place);
    await show(page);
    expect(find.text('None yet'), findsNothing);
    await looking;
    await tester.pump();
    expect(unread, findsOneWidget);
    expect(find.text('None yet'), findsNothing);

    drive.error = null;
    await nav.finder.lookIn(place);
    await tester.pump();
    expect(unread, findsNothing);
    await tester.tap(find.text('Backups here'));

    // What was found stays, and says it may be out of date.
    drive.error = const DriveError(DriveProblem.auth);
    await nav.finder.lookIn(place);
    await tester.pump();
    expect(unread, findsOneWidget);
    await show(nav.opened!.page);
    expect(find.text('Latest'), findsOneWidget);
    expect(unread, findsOneWidget);
  });
}
