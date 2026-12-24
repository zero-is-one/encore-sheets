import 'package:encore_sheets/core/storage/app_storage.dart';
import 'package:encore_sheets/features/reader/marks/score_marks.dart';
import 'package:flutter_test/flutter_test.dart';

import 'devices.dart';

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
    final some = Devices.usual.copyWith(annotations: false);
    await d.sync(options: some);
    await d.on('b');
    await d.sync(options: some);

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

  test('markings left out stay on their music when a piece starts on another '
      'page elsewhere', () async {
    final all = Devices.usual;
    await d.on('a');
    final book = await d.import();
    ScoreMarks.of(book.id)
      ..bookmarks.add(
        Bookmark(
          title: 'Waltz',
          start: 0,
          end: 2,
          color: markColors.first,
          ownItem: true,
        ),
      )
      ..changed();
    int piece() => d.byTitle('Waltz').id;
    List<String> inked() => [
      for (final e in (AppStorage.read('ink/${piece()}') ?? const {}).entries)
        if (int.tryParse(e.key) != null && (e.value! as List).isNotEmpty) e.key,
    ];
    await d.sync(options: all);
    await d.on('b');
    await d.sync(options: all);
    AppStorage.write('ink/${piece()}', {
      '1': [
        {
          'k': 'pen',
          'l': 0,
          'c': 4278190080,
          'w': 2.0,
          'p': [0.1, 0.1, 0.2, 0.2],
        },
      ],
    });
    ScoreMarks.of(piece())
      ..angles[1] = 2
      ..changed();
    final some = all.copyWith(annotations: false);
    await d.sync(options: some);

    await d.on('a');
    final marks = ScoreMarks.of(d.lib.scores.firstWhere((s) => !s.isItem).id);
    marks.bookmarks.single.start = 1;
    marks.changed();
    await d.sync(options: some);
    await d.on('b');
    await d.sync(options: some);
    expect(d.byTitle('Waltz').from, 1);
    expect(inked(), ['0']);
    expect(ScoreMarks.of(piece()).angles, {0: 2});
    for (final name in ['b', 'a', 'b']) {
      await d.on(name);
      await d.sync(options: all);
      expect(d.byTitle('Waltz').from, 1, reason: name);
      expect(inked(), ['0'], reason: name);
      expect(ScoreMarks.of(piece()).angles, {0: 2}, reason: name);
    }
  }, skip: 'Until the merge core is replaced');
}
