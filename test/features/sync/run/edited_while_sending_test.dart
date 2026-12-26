import 'dart:io';
import 'dart:typed_data';

import 'package:encore_sheets/core/library/file_hash.dart';
import 'package:encore_sheets/core/library/library.dart';
import 'package:encore_sheets/core/models/score.dart';
import 'package:encore_sheets/core/storage/app_storage.dart';
import 'package:encore_sheets/features/sync/cloud/cloud_files.dart';
import 'package:encore_sheets/features/sync/cloud/cloud_folder.dart';
import 'package:encore_sheets/features/sync/cloud/cloud_peer.dart';
import 'package:encore_sheets/features/sync/engine/planner.dart';
import 'package:encore_sheets/features/sync/local/local_side.dart';
import 'package:encore_sheets/features/sync/run/sync_peer.dart';
import 'package:flutter_test/flutter_test.dart';

import 'devices.dart';

/// Pages edited (by an AI assistant) while their PDF goes to a sync folder.
void main() {
  late Devices d;
  setUp(() => d = Devices());
  tearDown(() => d.close());

  // Sending the first of two PDFs, the [first] or the other is edited.
  for (final first in [true, false]) {
    test('the ${first ? 'one on its way' : 'next one'}: the folder only ever '
        'has whole ones, and other devices read them', () async {
      await d.on('a');
      final sent = await d.import(101);
      final next = await d.import();
      final s = first ? sent : next;
      d.drive.uploading = () => d.repage(s, Devices.music(200));
      await d.sync();
      expect(d.drive.uploading, isNull);
      // One edited once it was on its way goes with the next sync.
      await d.sync();
      expect(d.drive.files.keys.where((f) => f.endsWith('.pdf')), hasLength(2));
      expect(d.drive.files.keys.where(CloudFolder.isBeside), isEmpty);

      await d.on('b');
      await d.sync();
      Uint8List of(Score s) =>
          d.pdfOf(d.lib.scoreByUid(s.uid)!).readAsBytesSync();
      expect(of(s), Devices.music(200));
      expect(of(first ? next : sent), Devices.music(first ? 251 : 101));
    });
  }

  for (final audio in [false, true]) {
    test('${audio ? 'a track' : 'a PDF'} edited while it goes up leaves the '
        'place another device uses as it is', () async {
      await d.on('a');
      final s = await d.import();
      final track = AppStorage.file('audio/library/t.m4a')
        ..createSync(recursive: true)
        ..writeAsBytesSync(Devices.music(90));
      AppStorage.write('practice/${s.id}', {
        'track': {'path': 'audio/library/t.m4a', 'name': 't', 'ms': 9000},
      });
      await AppStorage.flush();
      final file = audio ? track : d.pdfOf(s);
      final (was, hash) = (file.readAsBytesSync(), await hashFile(file));
      final peer = d.folder() as CloudPeer;
      final here = LocalSide();
      final mine = await here.snapshot();
      final theirs = await peer.snapshot((_) {}, (_, _) {});
      final plan = Planner(mine, theirs, Devices.usual).run();
      final at = CloudFolder.beside(CloudFiles.wanted(mine)[hash]!, hash);
      // Another device puts it there first.
      await d.drive.write(at, was);
      d.drive.uploading = () async => file.writeAsBytesSync([7, 7, 7]);
      try {
        await peer.apply(plan.there, here.file, (_) {}, (_, _) {});
      } on SyncConflict {
        // Read again, and sent anew.
      }
      expect(d.drive.uploading, isNull);
      expect([
        for (final f in d.drive.files.values) hashBytes(f.bytes),
      ], contains(hash));
    });
  }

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
