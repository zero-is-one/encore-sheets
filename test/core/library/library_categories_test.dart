import 'package:encore_sheets/core/library/library.dart';
import 'package:encore_sheets/core/models/music_library.dart';
import 'package:encore_sheets/core/models/score.dart';
import 'package:flutter_test/flutter_test.dart';

const _my = MusicLibrary.starterUid;

void main() {
  late Library lib;
  late List<Score> scores;
  late String uid;

  Score score(int i) => lib.scores.firstWhere((s) => s.id == scores[i].id);

  setUp(() {
    lib = Library.shared = Library.sample();
    uid = lib.addCategory(_my, 'Instrument')!.uid;
    for (final v in ['Piano', 'Violin', 'Tuba']) {
      lib.addCategoryValue(_my, uid, v);
    }
    scores = lib.scores.take(3).toList();
    lib.updateAll([
      scores[0].withCategory(uid, ['Piano', 'Violin']),
      scores[1].withCategory(uid, ['Violin']),
      scores[2].withCategory(uid, ['Tuba']),
    ]);
  });

  test('a new category gets the next free color', () {
    final other = lib.addCategory(_my, 'Age group')!;
    expect(lib.categoriesOf(_my).map((c) => c.name), [
      'Instrument',
      'Age group',
    ]);
    expect(other.color, isNot(lib.categoriesOf(_my).first.color));
  });

  test('adding a value spelled like one already there keeps that one', () {
    expect(lib.addCategoryValue(_my, uid, 'piano'), 'Piano');
    expect(lib.addCategoryValue(_my, uid, '  '), isNull);
    expect(lib.categoriesOf(_my).single.values, ['Piano', 'Violin', 'Tuba']);
  });

  test('scores in the Trash follow, and merging is undone there', () {
    List<String> trashed() => lib.trash
        .firstWhere((t) => t.score.id == scores[1].id)
        .score
        .valuesIn(uid);
    lib.trashScores([scores[1].id]);
    final undo = lib.mergeCategoryValue(_my, uid, 'Violin', 'Tuba');
    expect(trashed(), ['Tuba']);
    undo();
    expect(trashed(), ['Violin']);
    lib
      ..renameCategoryValue(_my, uid, 'Violin', 'Fiddle')
      ..recover(scores[1].id);
    expect(score(1).valuesIn(uid), ['Fiddle']);
  });

  test('renaming a value renames it on every score', () {
    lib.renameCategoryValue(_my, uid, 'Violin', 'Fiddle');
    expect(lib.categoriesOf(_my).single.values, ['Piano', 'Fiddle', 'Tuba']);
    expect(score(0).valuesIn(uid), ['Piano', 'Fiddle']);
    expect(score(1).valuesIn(uid), ['Fiddle']);
    expect(lib.categoryCount(_my, uid, 'Fiddle'), 2);
  });

  test('renaming to a name already there merges the two', () {
    lib.renameCategoryValue(_my, uid, 'Violin', 'piano');
    expect(lib.categoriesOf(_my).single.values, ['Piano', 'Tuba']);
    expect(score(0).valuesIn(uid), ['Piano']);
    expect(score(1).valuesIn(uid), ['Piano']);
  });

  test('undoing a merge puts every score’s values back', () {
    final undo = lib.mergeCategoryValue(_my, uid, 'Violin', 'Piano');
    expect(lib.categoriesOf(_my).single.values, ['Piano', 'Tuba']);
    expect(score(1).valuesIn(uid), ['Piano']);
    undo();
    expect(lib.categoriesOf(_my).single.values, ['Piano', 'Violin', 'Tuba']);
    expect(score(0).valuesIn(uid), ['Piano', 'Violin']);
    expect(score(1).valuesIn(uid), ['Violin']);
    expect(score(2).valuesIn(uid), ['Tuba']);
  });

  test('deleting a value takes it off every score', () {
    lib.deleteCategoryValue(_my, uid, 'Violin');
    expect(lib.categoriesOf(_my).single.values, ['Piano', 'Tuba']);
    expect(score(0).valuesIn(uid), ['Piano']);
    expect(score(1).categories.containsKey(uid), isFalse);
  });

  test('values move to a new place', () {
    lib.moveCategoryValue(_my, uid, 2, 0);
    expect(lib.categoriesOf(_my).single.values, ['Tuba', 'Piano', 'Violin']);
  });

  test('one value per score keeps each score’s first', () {
    lib.editCategory(_my, uid, single: true);
    expect(lib.categoriesOf(_my).single.single, isTrue);
    expect(score(0).valuesIn(uid), ['Piano']);
    expect(score(1).valuesIn(uid), ['Violin']);
  });

  test('deleting a category takes its values off every score', () {
    lib.deleteCategory(_my, uid);
    expect(lib.categoriesOf(_my), isEmpty);
    for (var i = 0; i < 3; i++) {
      expect(score(i).categories, isEmpty);
    }
  });

  test('categories and score values survive JSON', () {
    final library = MusicLibrary.fromJson(lib.libraryByUid(_my)!.toJson());
    expect(library.categories.single.values, ['Piano', 'Violin', 'Tuba']);
    expect(Score.fromJson(score(0).toJson()).valuesIn(uid), [
      'Piano',
      'Violin',
    ]);
  });

  test('pieces of a book follow a renamed, merged or deleted value', () {
    final piece = lib.addItem(score(0), title: 'Piece', from: 0, to: 0);
    List<String> values() => lib.byId(piece.id).valuesIn(uid);
    lib.update(piece.withCategory(uid, ['Violin']));
    expect(lib.categoryCount(_my, uid, 'Violin'), 3);
    lib.renameCategoryValue(_my, uid, 'Violin', 'Fiddle');
    expect(values(), ['Fiddle']);
    final undo = lib.mergeCategoryValue(_my, uid, 'Fiddle', 'Piano');
    expect(values(), ['Piano']);
    undo();
    expect(values(), ['Fiddle']);
    lib.deleteCategoryValue(_my, uid, 'Fiddle');
    expect(values(), isEmpty);
  });
}
