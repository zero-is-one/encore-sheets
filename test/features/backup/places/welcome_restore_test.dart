import 'dart:io';

import 'package:encore_sheets/core/library/library.dart';
import 'package:encore_sheets/core/midi/midi_message.dart';
import 'package:encore_sheets/core/storage/app_storage.dart';
import 'package:encore_sheets/core/storage/secret_store.dart';
import 'package:encore_sheets/features/backup/places/backup_places.dart';
import 'package:encore_sheets/features/backup/places/library_restore.dart';
import 'package:encore_sheets/features/backup/widgets/welcome_restore.dart';
import 'package:encore_sheets/features/import/cloud/cloud_accounts.dart';
import 'package:encore_sheets/features/import/cloud/cloud_service.dart';
import 'package:encore_sheets/features/midi/midi_hub.dart';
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
    tmp = await Directory.systemTemp.createTemp('encore_welcome');
    SecretStore.fake = {};
    await AppStorage.init(dir: tmp);
    await Library.load();
    await Library.replaceWith(Library.sample());
    drive = MemoryDrive();
    account = await CloudAccounts.shared.add(
      service: CloudService.webDav,
      name: 'me@home',
    );
    BackupPlaces.shared = BackupPlaces(
      open: (_) async => drive,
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
    MidiHub.shared.load();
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

  for (final gone in [false, true]) {
    testWidgets('what is in memory is the restored library’s '
        '${gone ? 'when the screen was replaced' : 'before it is opened'}', (
      tester,
    ) async {
      final where = (kind: PlaceKind.cloud, ref: account.id);
      await tester.runAsync(() async {
        final pdf = AppStorage.file('scores/1.pdf');
        await pdf.parent.create(recursive: true);
        await pdf.writeAsString('music');
        final p = BackupPlaces.shared.add(where);
        await BackupPlaces.shared.save(p.id);
        pdf.deleteSync();
        await Library.replaceWith(Library.fromJson({'scores': <Object?>[]}));
      });
      MidiHub.shared
          .of(1)
          .messages
          .add(const MidiMessage(MidiKind.bankProgram, value: 5));
      Future<void> settle(bool Function() done) async {
        for (var i = 0; i < 300 && !done(); i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 10)),
          );
          await tester.pump();
        }
      }

      bool shows(String text) => find.text(text).evaluate().isNotEmpty;
      await tester.pumpWidget(
        LocalizedApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: WelcomeRestore(
                from: where,
                onCancel: () {},
                onOpen: () {},
                onFile: () {},
              ),
            ),
          ),
        ),
      );
      await settle(() => shows('Backup found'));
      drive.hold = true;
      await tester.tap(find.text('Restore'));
      await tester.pump();
      if (gone) await tester.pumpWidget(const SizedBox());
      await settle(
        () => gone ? MidiHub.shared.scores.isEmpty : shows('Open library'),
      );
      final midi = [...MidiHub.shared.scores.keys];
      drive.release();
      await settle(() => !LibraryRestore.shared.active);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 1));
      await tester.runAsync(Library.load);
      expect(Library.shared.scores, isNotEmpty);
      expect(midi, isEmpty);
    });
  }
}
