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
