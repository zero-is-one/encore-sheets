import 'dart:io';
import 'dart:typed_data';

import 'dart:ui';

import 'package:encore_sheets/core/library/library.dart';
import 'package:encore_sheets/core/storage/app_storage.dart';
import 'package:encore_sheets/core/text_reader/text_reader.dart';
import 'package:encore_sheets/core/text_reader/text_word.dart';
import 'package:encore_sheets/features/import/import_options.dart';
import 'package:encore_sheets/features/import/job/import_job.dart';
import 'package:encore_sheets/features/import/job/import_units.dart';
import 'package:encore_sheets/features/import/naming/first_page.dart';
import 'package:encore_sheets/features/import/scan/scan_models.dart';
import 'package:encore_sheets/features/import/scan/scan_namer.dart';
import 'package:file_selector/file_selector.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pdfrx/pdfrx.dart';

/// Reads [title] in large letters at the top of any page.
class _Reader extends TextReader {
  _Reader(this.title);

  String title;
  int reads = 0;

  @override
  Future<List<TextWord>?> read(GrayPicture picture, {bool list = false}) async {
    reads++;
    return [TextWord(title, const Rect.fromLTWH(0.4, 0.02, 0.2, 0.04))];
  }
}

/// A real first page, of a song called Therese.
final _photo = File('test/features/reader/marks/systems/scans/lied.jpg')
    .readAsBytesSync();

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late _Reader reader;
  late Directory dir;
  setUp(() async {
    TextReader.shared = reader = _Reader('Therese');
    await pdfrxInitialize();
    dir = Directory.systemTemp.createTempSync('encore-read-names-');
    await AppStorage.init(dir: dir);
    await Library.load();
  });
  tearDown(() async {
    TextReader.shared = const DeviceTextReader();
    await Library.close();
    AppStorage.reset();
    dir.deleteSync(recursive: true);
  });

  Future<String> import(String name, {ImportOptions? options}) async {
    final file = XFile.fromData(_photo, name: name, path: name);
    final report = await ImportJob(
      importUnits([file], joinImages: true),
      options ?? const ImportOptions(duplicates: DuplicateRule.addAgain),
      library: Library.shared,
    ).run();
    return report.outcomes.single.scores.single.title;
  }

  test('a scan called after its number gets the title on its page', () async {
    expect(await import('scan_0042.jpg'), 'Therese');
  });

  test('a real name, a typed title and the switch come first', () async {
    expect(await import('Misty.jpg'), 'Misty');
    expect(
      await import(
        'scan_0042.jpg',
        options: const ImportOptions(
          title: 'Typed',
          duplicates: DuplicateRule.addAgain,
        ),
      ),
      'Typed',
    );
    await import(
      'scan_0042.jpg',
      options: const ImportOptions(
        readNames: false,
        duplicates: DuplicateRule.addAgain,
      ),
    );
    expect(reader.reads, 0);
  });

  test('names a new scan until the user does', () async {
    final session = ScanSession(sourcePages: 0);
    final namer = ScanNamer(session);
    addTearDown(session.dispose);
    addTearDown(namer.dispose);
    Future<void> settled(bool Function() done) async {
      for (var i = 0; i < 200 && !done(); i++) {
        await Future<void>.delayed(const Duration(milliseconds: 50));
      }
      expect(done(), isTrue);
    }

    session.addPhoto(Uint8List.fromList(_photo), wholePhotoCorners, 0.77);
    await settled(() => namer.name.text == 'Therese');
    expect(session.name, 'Therese');

    session.rename('My name');
    reader.title = 'Other';
    session.rotateSelected();
    await settled(() => reader.reads == 2);
    expect(session.name, 'My name');
  });

  // Windows reads it itself, if a language it can read is set up.
  test('reads a real page', () async {
    TextReader.shared = const DeviceTextReader();
    final names = await readPhotoNames(_photo);
    expect(names.title, 'Therese');
  }, skip: !Platform.isWindows);
}
