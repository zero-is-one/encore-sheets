import 'package:encore_sheets/core/library/library.dart';
import 'package:encore_sheets/core/models/score.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  setUp(() => Library.shared = Library.sample());

  Score book() => Library.shared.scores.first.copyWith(
    composer: 'Various',
    era: 'Jazz',
    tags: ['fake book'],
  );

  test('an item starts with its book details and shows its pages', () {
    final lib = Library.shared;
    final parent = book();
    lib.update(parent);
    final item = lib.addItem(
      lib.byId(parent.id),
      title: 'Autumn Leaves',
      from: 41,
      to: 42,
    );
    expect(item.isItem, isTrue);
    expect(item.parent, parent.uid);
    expect((item.from, item.to, item.pages), (41, 42, 2));
    expect(item.composer, 'Various');
    expect(item.era, 'Jazz');
    expect(item.tags, ['fake book']);
    expect(item.uid, isNot(parent.uid));
    expect(lib.parentOf(item)?.id, parent.id);
    expect(lib.itemsOf(lib.byId(parent.id)).map((s) => s.id), [item.id]);
  });

  test('item fields survive saving; plain scores leave them out', () {
    final lib = Library.shared;
    final item = lib.addItem(lib.scores.first, title: 'Misty', from: 3, to: 5);
    final back = Library.fromJson(lib.toJson());
    final r = back.byId(item.id);
    expect((r.parent, r.from, r.to), (item.parent, 3, 5));
    expect(lib.scores.last.toJson().containsKey('parent'), isFalse);
  });

  test('trashing a book takes its items; recovering brings them back', () {
    final lib = Library.shared;
    final parent = lib.scores.first;
    final a = lib.addItem(parent, title: 'A', from: 0, to: 0);
    final b = lib.addItem(parent, title: 'B', from: 1, to: 1);
    lib.trashScores([parent.id]);
    expect(lib.isTrashed(a.id) && lib.isTrashed(b.id), isTrue);
    lib.recover(parent.id);
    expect(lib.isTrashed(a.id) || lib.isTrashed(b.id), isFalse);
  });

  test('recovering an item brings back its book', () {
    final lib = Library.shared;
    final parent = lib.scores.first;
    final a = lib.addItem(parent, title: 'A', from: 0, to: 0);
    lib.trashScores([parent.id]);
    lib.recover(a.id);
    expect(lib.isTrashed(parent.id), isFalse);
    expect(lib.isTrashed(a.id), isFalse);
  });

  test('recovered scores go back where they were among the recents', () {
    final lib = Library.shared;
    List<int> order() => [for (final s in lib.scores) s.id];
    final all = order();
    final now = DateTime.now();
    lib.updateAll([
      for (final (i, id) in all.indexed)
        lib.byId(id).copyWith(openedAt: now.subtract(Duration(hours: i + 1))),
    ]);
    // Never opened: one added since, with a piece of the last opened.
    lib.add(
      Score(
        id: lib.nextScoreId,
        title: 'New',
        addedAt: now.subtract(const Duration(minutes: 1)),
      ),
    );
    final piece = lib.addItem(lib.byId(all.first), title: 'A', from: 0, to: 0);
    final before = order();
    for (final id in [before[1], all.first, all[3], all.last]) {
      lib
        ..trashScores([id])
        ..recover(id);
      expect(order(), before);
    }
    lib
      ..trashScores([all.first])
      ..recover(piece.id);
    expect(order(), before);
  });

  test('a score opened after an import goes back ahead of it', () {
    final lib = Library.shared;
    final old = lib.scores[4].id;
    lib
      ..add(
        Score(
          id: lib.nextScoreId,
          title: 'New',
          addedAt: DateTime.now().subtract(const Duration(minutes: 1)),
        ),
      )
      ..opened(old)
      ..trashScores([old])
      ..recover(old);
    expect(lib.scores.first.id, old);
  });

  test('trashing an item leaves its book', () {
    final lib = Library.shared;
    final parent = lib.scores.first;
    final a = lib.addItem(parent, title: 'A', from: 0, to: 0);
    lib.trashScores([a.id]);
    expect(lib.isTrashed(parent.id), isFalse);
  });

  test('an item reads its book PDF', () {
    final lib = Library.shared;
    final parent = lib.scores.first;
    lib.update(parent.copyWith(file: 'asset:assets/book.pdf'));
    final a = lib.addItem(lib.byId(parent.id), title: 'A', from: 2, to: 3);
    expect(a.file, isNull);
    expect(Library.assetOf(a), 'assets/book.pdf');
  });

  test('composers and genres are the comma-separated values', () {
    const s = Score(
      id: 1,
      title: 'Oklahoma!',
      composer: 'Richard Rodgers, Oscar Hammerstein II',
      era: 'Musical, Show tune ,',
    );
    expect(s.composers, ['Richard Rodgers', 'Oscar Hammerstein II']);
    expect(s.genres, ['Musical', 'Show tune']);
    expect(s.composerSurname, 'Rodgers');
    expect(const Score(id: 2, title: 'x').composerSurname, '');
  });
}
