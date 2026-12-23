import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:encore_sheets/core/device_id.dart';
import 'package:encore_sheets/core/library/library.dart';
import 'package:encore_sheets/core/storage/app_storage.dart';
import 'package:encore_sheets/core/storage/disk_space.dart';
import 'package:encore_sheets/core/widgets/encore_widgets.dart';
import 'package:encore_sheets/features/backup/places/backup_folder.dart';
import 'package:encore_sheets/features/backup/places/backup_places.dart';
import 'package:encore_sheets/features/backup/places/folder_drive.dart';
import 'package:encore_sheets/features/backup/places/place_drives.dart';
import 'package:encore_sheets/features/backup/widgets/free_up_space.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/localized_app.dart';

/// Saving something until [end].
class _Busy extends BackupPlaces {
  bool _saving = true;

  @override
  String? get running => _saving ? 'device' : null;

  void end() {
    _saving = false;
    notifyListeners();
  }
}

String _hash(int n) => '$n'.padLeft(40, '0');

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);
  late Directory tmp;

  setUp(() async {
    DiskSpace.fake = (_) => 50 * 1024 * 1024;
    tmp = await Directory.systemTemp.createTemp('free_up');
    await AppStorage.init(dir: tmp);
    await Library.load();
    PlaceDrives.debugDeviceFolder = Directory('${tmp.path}/backups');
    BackupPlaces.shared = BackupPlaces();
  });

  tearDown(() async {
    PlaceDrives.debugDeviceFolder = null;
    BackupPlaces.shared = BackupPlaces();
    await Library.close();
    AppStorage.reset();
    DiskSpace.fake = null;
    await tmp.delete(recursive: true);
  });

  Future<BackupFolder> folder() async {
    final f = BackupFolder(
      FolderDrive(Directory('${tmp.path}/backups')),
      shared: false,
    );
    await f.open();
    return f;
  }

  /// A copy made on the [day]th, with a file of its own, or the one of
  /// [fileOf]'s.
  Future<void> put(int day, {bool kept = false, int? fileOf}) async {
    final f = await folder();
    final n = fileOf ?? day;
    final file = (path: 'scores/$n.pdf', hash: _hash(n), size: 1024 * 1024);
    await f.drive.write(BackupFolder.fileAt(file.hash), Uint8List(file.size));
    await f.add(
      BackupCopy(
        deviceId: DeviceId.current,
        deviceName: 'Tablet',
        made: DateTime(2026, 1, day),
        scores: 1,
        setlists: 0,
        kept: kept,
        files: [file],
      ),
    );
  }

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 15; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 40)),
      );
      await tester.pump();
    }
  }

  Future<void> open(WidgetTester tester) async {
    await tester.pumpWidget(
      LocalizedApp(
        home: Scaffold(body: FreeUpSpace(onClose: () {})),
      ),
    );
    await settle(tester);
  }

  testWidgets('deletes the older copies, after asking', (tester) async {
    await tester.runAsync(() async {
      await put(1);
      await put(2);
      await put(3);
      await put(4, kept: true);
    });
    await open(tester);
    expect(
      find.textContaining('4 backups on this device take'),
      findsOneWidget,
    );
    expect(find.textContaining('50.0 MB is free'), findsOneWidget);
    expect(
      find.text('Backups you made yourself are left alone.'),
      findsOneWidget,
    );
    await tester.tap(find.text('Delete 2 older backups (2.0 MB)'));
    await tester.pump();
    Future<List<int>> days() async => [
      for (final c in await (await folder()).list()) c.made.day,
    ];
    expect(await tester.runAsync(days), hasLength(4));
    await tester.tap(find.text('Delete'));
    await settle(tester);
    expect(await tester.runAsync(days), [4, 3]);
    expect(Directory('${tmp.path}/backups/files').listSync(), hasLength(2));
    expect(find.textContaining('no older backups to delete'), findsOneWidget);
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('the older copies stay while a restore needs one', (
    tester,
  ) async {
    await tester.runAsync(() async {
      await put(1);
      await put(2);
    });
    final state = File('${tmp.path}/backup-restore.json');
    final waiting = {
      'from': whereToJson((kind: PlaceKind.device, ref: '')),
      'files': 1,
      'bytes': 1,
      'left': [
        {'p': 'scores/1.pdf', 'h': _hash(1), 's': 1024 * 1024},
      ],
    };
    // Begun after they were found.
    await open(tester);
    state.writeAsStringSync(jsonEncode(waiting));
    await tester.tap(find.byType(AmberButton));
    await tester.pump();
    await tester.tap(find.text('Delete'));
    await settle(tester);
    expect(File('${tmp.path}/backups/files/${_hash(1)}').existsSync(), isTrue);
    expect(find.byType(AmberButton), findsNothing);

    // One that replaces a library which still needs it.
    state.writeAsStringSync(
      jsonEncode({
        'from': whereToJson((kind: PlaceKind.cloud, ref: 'x')),
        'left': <Object?>[],
        'was': waiting,
      }),
    );
    await tester.pumpWidget(const SizedBox());
    await open(tester);
    expect(find.byType(AmberButton), findsNothing);

    state.deleteSync();
    await tester.pumpWidget(const SizedBox());
    await open(tester);
    expect(find.byType(AmberButton), findsOneWidget);
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('can be deleted once a backup under way is done', (tester) async {
    await tester.runAsync(() async {
      await put(1);
      await put(2);
    });
    final busy = _Busy();
    BackupPlaces.shared = busy;
    await open(tester);
    await tester.tap(find.byType(AmberButton), warnIfMissed: false);
    await tester.pump();
    expect(find.text('Delete'), findsNothing);
    busy.end();
    await tester.pump();
    await tester.tap(find.byType(AmberButton));
    await tester.pump();
    expect(find.text('Delete'), findsOneWidget);
  });

  testWidgets('a backup made meanwhile keeps its files', (tester) async {
    await tester.runAsync(() async {
      await put(1);
      await put(2);
    });
    await open(tester);
    // It holds again what only the oldest had.
    await tester.runAsync(() => put(3, fileOf: 1));
    await tester.tap(find.byType(AmberButton));
    await tester.pump();
    await tester.tap(find.text('Delete'));
    await settle(tester);
    expect(File('${tmp.path}/backups/files/${_hash(1)}').existsSync(), isTrue);
    await tester.pump(const Duration(seconds: 1));
  });

  test('a copy dated in the future isn’t taken for the latest', () {
    BackupCopy on(int day) => BackupCopy(
      deviceId: DeviceId.current,
      deviceName: '',
      made: DateTime(2026, 1, day),
      scores: 1,
      setlists: 0,
      files: const [],
    );
    final older = olderBackups([
      for (final day in [9, 3, 2, 1]) on(day),
    ], DateTime(2026, 1, 4));
    expect([for (final c in older) c.made.day], [2, 1]);
  });

  testWidgets('the only backup is not offered', (tester) async {
    await tester.runAsync(() => put(1));
    await open(tester);
    expect(
      find.textContaining('1 backup on this device takes'),
      findsOneWidget,
    );
    expect(find.textContaining('no older backups to delete'), findsOneWidget);
    await tester.pump(const Duration(seconds: 1));
  });
}
