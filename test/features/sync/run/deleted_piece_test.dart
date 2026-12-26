import 'package:encore_sheets/core/library/library.dart';
import 'package:encore_sheets/features/sync/run/sync_session.dart';
import 'package:flutter_test/flutter_test.dart';

import 'devices.dart';

/// A piece deleted by itself stays deleted when its book, deleted too,
/// comes back because another device changed it: only the pieces deleted
/// along with the book come back with it.
void main() {
  late Devices d;
  setUp(() => d = Devices());
  tearDown(() => d.close());

  Future<void> wait() => Future<void>.delayed(const Duration(milliseconds: 5));

  List<String> titles() => [for (final s in d.lib.scores) s.title]..sort();

  /// Three devices with a book and two pieces of it.
  Future<void> shared() async {
    await d.on('a');
    final book = await d.import();
    d.lib
      ..addItem(book, title: 'Aria', from: 0, to: 0)
      ..addItem(book, title: 'Waltz', from: 1, to: 1);
    for (final name in ['a', 'b', 'c']) {
      await d.on(name);
      await d.sync();
      expect(d.lib.scores, hasLength(3));
    }
  }

  void delete(String title) => d.lib.trashScores([d.byTitle(title).id]);

  /// Device c, which heard of nothing, changes the book; then all sync.
  Future<void> bookIsBack() async {
    await d.on('c');
    final book = d.byTitle('Piece 251');
    d.lib.update(book.copyWith(composer: 'Bach'));
    for (final name in ['c', 'a', 'b', 'c', 'a', 'b']) {
      await d.on(name);
      await d.sync();
    }
    for (final name in ['a', 'b', 'c']) {
      await d.on(name);
      expect(titles(), ['Piece 251', 'Waltz'], reason: name);
    }
  }

  test('deleted before its book on one device', () async {
    await shared();
    await d.on('a');
    delete('Aria');
    await wait();
    delete('Piece 251');
    await wait();
    // Device b passes it on.
    await d.sync();
    await d.on('b');
    await d.sync();
    expect(d.lib.scores, isEmpty);
    // Recovering the book there leaves it out as well.
    expect({for (final t in d.lib.trash) t.deletedAt}, hasLength(2));
    await bookIsBack();
  });

  test('elsewhere, seen in a preview, still comes back with its book from the '
      'Trash here', () async {
    await shared();
    await d.on('a');
    delete('Aria');
    await wait();
    delete('Piece 251');
    await wait();
    await d.on('b');
    delete('Piece 251');
    await wait();
    await d.on('a');
    await d.sync();

    await d.on('b');
    Future<SyncSession> look() async {
      final s = SyncSession(d.folder(), Devices.usual);
      addTearDown(s.dispose);
      await s.prepare();
      expect(s.failure, isNull);
      return s;
    }

    final s = await look();
    expect(s.preview!.changes, 0);
    // A sync would tell.
    expect(s.upToDate, isFalse);
    await wait();
    final book = d.lib.trash.firstWhere((t) => !t.score.isItem).score;
    d.lib.recover(book.id);
    expect(titles(), ['Aria', 'Piece 251', 'Waltz']);

    delete('Piece 251');
    await d.sync();
    expect((await look()).upToDate, isTrue);
  });

  for (final (alone, erased) in [
    (true, false),
    (false, false),
    (true, true),
    (false, true),
  ]) {
    test(
      'deleted on one device, and its book on another${alone ? '' : ' and '
                'then there too'}${erased ? ', out of the Trash' : ''}',
      () async {
        await shared();
        await d.on('a');
        delete('Aria');
        await wait();
        await d.on('b');
        delete('Piece 251');
        await wait();
        await d.sync();
        await d.on('a');
        if (!alone) {
          delete('Piece 251');
          await wait();
        }
        final aria = d.lib.trash.last.deletedAt;
        if (erased) d.lib.emptyTrash();
        await d.sync();
        final again = (await d.sync()).preview!.there.toJson();
        expect(again.containsKey('deleted'), isFalse);
        expect(d.lib.scores, isEmpty);

        await d.on('b');
        final before = {
          for (final t in d.lib.trash) t.score.title: t.keptSince,
        };
        await d.sync();
        final t = d.lib.trash.firstWhere((t) => t.score.title == 'Aria');
        if (alone) expect(t.deletedAt.isAtSameMomentAs(aria), isTrue);
        expect(t.keptSince.isBefore(before['Aria']!), isFalse);
        await bookIsBack();
      },
    );
  }
}
