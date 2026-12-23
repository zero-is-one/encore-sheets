import 'package:encore_sheets/core/storage/app_storage.dart';
import 'package:encore_sheets/features/sync/model/sync_options.dart';
import 'package:flutter_test/flutter_test.dart';

import 'devices.dart';

String? _track(int id) =>
    (AppStorage.read('practice/$id')?['track'] as Map?)?['path'] as String?;

/// What a sync left out, brought along by a later one.
void main() {
  late Devices d;
  setUp(() => d = Devices());
  tearDown(() => d.close());

  test('parts left out of the first sync come with a later one', () async {
    await d.on('a');
    final s = await d.import();
    d.lib.update(d.lib.byId(s.id).copyWith(composer: 'Bach', rating: 4));
    AppStorage.write('ink/${s.id}', {
      '0': [
        {
          'k': 'pen',
          'l': 0,
          'c': 4278190080,
          'w': 2.0,
          'p': [0.1, 0.1, 0.2, 0.2],
        },
      ],
    });
    final some = Devices.usual.copyWith(details: false, annotations: false);
    await d.sync(options: some);
    await d.on('b');
    await d.sync(options: some);
    expect(d.score.composer, isEmpty);

    for (final name in ['a', 'b', 'a']) {
      await d.on(name);
      await d.sync();
      final ink = AppStorage.read('ink/${d.score.id}');
      expect(d.score.composer, 'Bach', reason: name);
      expect(d.score.rating, 4, reason: name);
      expect(ink!['0'], hasLength(1), reason: name);
      expect(ink['layers'], isNull, reason: name);
    }
  });

  test('a track synced without its file comes once files are sent', () async {
    final settings = Devices.usual.copyWith(audio: AudioMode.noTransfer);
    final files = Devices.usual.copyWith(audio: AudioMode.transfer);
    // Which of two equally old versions wins depends on what's in them.
    for (var i = 0; i < 6; i++) {
      await d.on('a');
      final s = await d.import(101 + i);
      final file = 'audio/${s.id}/track.m4a';
      AppStorage.file(file)
        ..parent.createSync(recursive: true)
        ..writeAsBytesSync(List.filled(500, i));
      AppStorage.write('practice/${s.id}', {
        'track': {'path': file, 'name': 'Track $i', 'ms': 1000},
      });
      await d.sync(options: settings);
      await d.on('b');
      await d.sync(options: settings);
      expect(_track(d.byTitle(s.title).id), isNull);
      // Nobody has sent the file yet.
      await d.sync(options: files);
      for (final name in ['a', 'b', 'a']) {
        await d.on(name);
        await d.sync(options: files);
        final path = _track(d.byTitle(s.title).id);
        expect(path, isNotNull, reason: name);
        expect(AppStorage.file(path!).readAsBytesSync().first, i);
      }
    }
  });
}
