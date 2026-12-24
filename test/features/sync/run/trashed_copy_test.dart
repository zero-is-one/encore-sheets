import 'package:encore_sheets/core/library/library.dart';
import 'package:encore_sheets/core/models/score.dart';
import 'package:encore_sheets/core/storage/app_storage.dart';
import 'package:flutter_test/flutter_test.dart';

import 'devices.dart';

/// Scores that come back over the copy in a device's Trash.
void main() {
  late Devices d;
  setUp(() => d = Devices());
  tearDown(() => d.close());

  Map<String, Object?> ink(int page) => {
    '$page': [
      {
        'k': 'pen',
        'l': 0,
        'c': 4278190080,
        'w': 2.0,
        'p': [0.1, 0.1, 0.2, 0.2],
      },
    ],
  };

  /// The page the bookmark of score [id] is on.
  Object? codaOf(int id) =>
      ((AppStorage.read('marks/$id')!['bookmarks']! as List).single
          as Map)['start'];
  Map<String, Object?> marks(int page) => {
    'bookmarks': [
      {'title': 'Coda', 'start': page},
    ],
  };
  Iterable<String>? inkOf(Score s) =>
      AppStorage.read('ink/${s.id}')?.keys
          .where((k) => int.tryParse(k) != null);

  /// Device b changes the score with [change] and deletes it; a recovers its
  /// own older copy; b hears of that.
  Future<void> comesBack(
    Future<void> Function() change, {
    Future<void> Function()? recovered,
  }) async {
    await d.on('a');
    await d.import();
    await d.sync();
    await d.on('b');
    await d.sync();
    await change();
    await AppStorage.flush();
    d.lib.trashScores([for (final s in d.lib.scores) s.id]);
    await d.sync();
    await d.on('a');
    await d.sync();
    d.lib.recover(d.lib.trash.single.score.id);
    await recovered?.call();
    await d.sync();
    await d.on('b');
    await d.sync();
  }

  test('what was changed before it was deleted is kept', () async {
    await comesBack(() async {
      AppStorage.write('ink/${d.score.id}', ink(1));
      d.lib.update(d.score.copyWith(composer: 'Bach'));
    });
    for (final name in ['b', 'a', 'b']) {
      await d.on(name);
      await d.sync();
      expect(inkOf(d.score), ['1'], reason: name);
      expect(d.score.composer, 'Bach', reason: name);
    }
  });

  test('pages moved before it was deleted stay with what is on them', () async {
    await comesBack(
      () async {
        await d.repage(d.score, Devices.music(200));
        AppStorage.write('ink/${d.score.id}', ink(2));
        AppStorage.write('marks/${d.score.id}', marks(2));
      },
      // Later than the other's bookmark.
      recovered: () async {
        await Future<void>.delayed(const Duration(milliseconds: 5));
        d.lib.update(d.score.copyWith(composer: 'Handel'));
        AppStorage.write('marks/${d.score.id}', marks(0));
      },
    );
    for (final name in ['b', 'a', 'b']) {
      await d.on(name);
      await d.sync();
      expect(d.pdfOf(d.score).readAsBytesSync(), Devices.music(200));
      expect(inkOf(d.score), ['2'], reason: name);
      expect(codaOf(d.score.id), 2, reason: name);
      expect(d.score.composer, 'Handel', reason: name);
    }
  });

  test('pages moved since bring what is on them', () async {
    await comesBack(
      () async => AppStorage.write('ink/${d.score.id}', ink(1)),
      recovered: () async {
        await d.repage(d.score, Devices.music(200));
        AppStorage.write('ink/${d.score.id}', ink(2));
      },
    );
    expect(d.pdfOf(d.score).readAsBytesSync(), Devices.music(200));
    // With what was marked there before it was deleted.
    expect(inkOf(d.score), unorderedEquals(['1', '2']));
  });

  test('a bookmark added in a setlist to a deleted score is kept when '
      'another device recovers it', () async {
    await d.on('a');
    await d.import();
    AppStorage.write('marks/${d.score.id}', marks(0));
    await d.sync();
    await d.on('b');
    await d.sync();
    await d.on('a');
    d.lib.trashScores([d.score.id]);
    await d.sync();
    await d.on('b');
    await d.sync();
    final gone = d.lib.trash.single;
    AppStorage.write('marks/${gone.score.id}', marks(2));
    await AppStorage.flush();
    await d.on('b');
    final now = d.lib.trash.single;
    expect(now.deletedAt, gone.deletedAt);
    expect(now.arrivedAt, gone.arrivedAt);
    expect(now.score.edited.keys, gone.score.edited.keys);
    await d.on('a');
    d.lib.recover(d.lib.trash.single.score.id);
    await d.sync();
    await d.on('b');
    await d.sync();
    for (final name in ['b', 'a', 'b']) {
      await d.on(name);
      await d.sync();
      expect(codaOf(d.score.id), 2, reason: name);
    }
  });

  test('markings another device adds to a deleted score join the ones here, '
      'also in the syncs after', () async {
    Map<String, Object?> stroke(double x) => {
      'k': 'pen',
      'l': 0,
      'c': 4278190080,
      'w': 2.0,
      'p': [x, x, 0.9, 0.9],
    };
    await d.on('a');
    await d.import();
    await d.sync();
    await d.on('b');
    await d.sync();
    await d.on('a');
    AppStorage.write('ink/${d.score.id}', {
      '0': [stroke(0.1)],
      '1': [stroke(0.2)],
    });
    await d.sync();
    d.lib.trashScores([d.score.id]);
    await d.sync();
    await d.on('b');
    AppStorage.write('ink/${d.score.id}', {
      '0': [stroke(0.3)],
    });
    await d.sync();
    for (final name in ['a', 'a', 'b', 'a', 'b']) {
      await d.on(name);
      await d.sync();
      final ink = AppStorage.read('ink/${d.score.id}')!;
      Set<Object?> on(String page) => {
        for (final i in ink[page] as List? ?? const [])
          ((i as Map)['p'] as List).first,
      };
      expect(on('0'), {0.1, 0.3}, reason: name);
      expect(on('1'), {0.2}, reason: name);
      expect((ink['layers']! as List).length, 1, reason: name);
      // The later one shows.
      expect(((ink['0']! as List).first as Map)['p'], stroke(0.3)['p']);
    }
  });

  test('a backup that is merged replaces it', () async {
    await d.on('a');
    await d.import();
    AppStorage.write('ink/${d.score.id}', ink(0));
    final before = await d.snapshot();
    AppStorage.write('ink/${d.score.id}', ink(1));
    d.lib.trashScores([d.score.id]);
    await d.merge(before);
    expect(inkOf(d.score), ['0']);
  });

  test('a backup without PDFs leaves pages moved since with what is on them, '
      'and brings the rest', () async {
    await d.on('a');
    await d.import();
    d.lib.update(d.score.copyWith(composer: 'Bach'));
    AppStorage.write('ink/${d.score.id}', ink(0));
    AppStorage.write('marks/${d.score.id}', marks(0));
    final piece = d.lib.addItem(d.score, title: 'Aria', from: 1, to: 1);
    final before = await d.snapshot();
    final book = d.lib.scores.firstWhere((s) => !s.isItem);
    await d.repage(book, Devices.music(200), order: [null, 0, 1, 2]);
    d.lib.update(d.lib.byId(book.id).copyWith(composer: 'Handel'));
    d.lib.update(d.lib.byId(piece.id).copyWith(from: 2, to: 2));
    AppStorage.write('ink/${book.id}', ink(1));
    AppStorage.write('marks/${book.id}', marks(1));
    await AppStorage.flush();
    d.lib.trashScores([book.id, piece.id]);
    await d.merge(before);
    final back = d.lib.byId(book.id);
    expect(d.pdfOf(back).readAsBytesSync(), Devices.music(200));
    expect(back.pages, 4);
    expect(inkOf(back), ['1']);
    expect(codaOf(back.id), 1);
    expect(back.composer, 'Bach');
    expect(d.lib.byId(piece.id).from, 2);
  });
}
