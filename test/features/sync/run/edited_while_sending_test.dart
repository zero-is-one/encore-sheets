import 'dart:io';
import 'dart:typed_data';

import 'package:encore_sheets/core/storage/app_storage.dart';
import 'package:encore_sheets/features/sync/cloud/cloud_folder.dart';
import 'package:flutter_test/flutter_test.dart';

import 'devices.dart';

/// Pages edited (by an AI assistant) while their PDF goes to a sync folder.
void main() {
  late Devices d;
  setUp(() => d = Devices());
  tearDown(() => d.close());

  test('the folder gets the PDF as it is now, and other devices read '
      'it', () async {
    await d.on('a');
    await d.import(101);
    final s = await d.import();
    d.drive.uploading = () => d.repage(s, Devices.music(200));
    await d.sync();
    expect(d.drive.uploading, isNull);
    expect(d.drive.files.keys.where((f) => f.endsWith('.pdf')), hasLength(2));
    expect(d.drive.files.keys.where(CloudFolder.isBeside), isEmpty);

    await d.on('b');
    await d.sync();
    expect(
      d.pdfOf(d.byTitle('Piece 251')).readAsBytesSync(),
      Devices.music(200),
    );
    expect(
      d.pdfOf(d.byTitle('Piece 101')).readAsBytesSync(),
      Devices.music(101),
    );
  });

  test('a second score with that PDF, added on another device, gets it as it '
      'was', () async {
    await d.on('a');
    final s = await d.import();
    await d.sync();
    await d.on('b');
    await d.sync();
    d.lib.update((await d.import()).copyWith(title: 'Second'));
    await d.sync();

    await d.on('a');
    await d.import(101);
    d.drive.uploading = () => d.repage(s, Devices.music(200));
    await d.sync();
    expect(d.drive.uploading, isNull);
    void expectBoth() {
      Uint8List of(String title) => d.pdfOf(d.byTitle(title)).readAsBytesSync();
      expect(of('Piece 251'), Devices.music(200));
      expect(of('Second'), Devices.music(251));
      final left = Directory(AppStorage.file('scores').path).listSync();
      expect(left.where((f) => f.path.endsWith('.sync')), isEmpty);
    }

    expectBoth();
    await d.on('b');
    await d.sync();
    expectBoth();
  });
}
