import 'package:encore_sheets/core/library/library.dart';
import 'package:encore_sheets/core/models/music_library.dart';
import 'package:encore_sheets/core/models/score.dart';
import 'package:encore_sheets/core/values/value_merges.dart';
import 'package:encore_sheets/core/values/value_vocab.dart';
import 'package:flutter_test/flutter_test.dart';

const _my = MusicLibrary.starterUid;

void main() {
  late Library lib;
  late List<Score> scores;

  Score score(int i) =>
      (lib.tryById(scores[i].id) ??
      lib.trash.firstWhere((t) => t.score.id == scores[i].id).score);

  setUp(() {
    ValueMerges.shared.load();
    lib = Library.shared = Library.sample();
    scores = lib.scores.take(4).toList();
    lib.updateAll([
      scores[0].copyWith(composer: 'J.S. Bach', tags: ['Xmas']),
      scores[1].copyWith(composer: 'Bach, J.S. Bach'),
      scores[2].copyWith(composer: 'Johann Sebastian Bach'),
      scores[3].copyWith(composer: 'Bach', tags: ['Church', 'Xmas']),
    ]);
  });

  ValueMerge bach() => lib.mergeValues(_my, ValueKind.composers, [
    'Bach',
    'J.S. Bach',
    'Johann Sebastian Bach',
  ], 'Johann Sebastian Bach')!;

  test('every score gets the kept name once', () {
    final m = bach();
    for (var i = 0; i < 4; i++) {
      expect(score(i).composer, 'Johann Sebastian Bach');
    }
    expect(m.count, 3);
    expect(m.from, ['Bach', 'J.S. Bach']);
    expect(ValueMerges.shared.of(_my), [m]);
  });

  test('undo puts each score’s own names back', () {
    lib.undoMerge(bach());
    expect(
      [for (var i = 0; i < 4; i++) score(i).composer],
      ['J.S. Bach', 'Bach, J.S. Bach', 'Johann Sebastian Bach', 'Bach'],
    );
    expect(ValueMerges.shared.of(_my), isEmpty);
  });

  test('undo leaves what was changed since', () {
    final m = bach();
    lib
      ..update(score(0).copyWith(composer: 'Vivaldi'))
      ..update(score(3).copyWith(composer: 'Gounod, Johann Sebastian Bach'))
      ..undoMerge(m);
    expect(score(0).composer, 'Vivaldi');
    expect(score(3).composer, 'Gounod, Bach');
  });

  test('scores in the Trash follow, and aren’t counted', () {
    lib.trashScores([scores[3].id]);
    final m = bach();
    expect(m.count, 2);
    expect(score(3).composer, 'Johann Sebastian Bach');
    lib.undoMerge(m);
    expect(score(3).composer, 'Bach');
  });

  test('another library’s scores stay as they are', () {
    final band = lib.addLibrary('Band');
    lib.update(score(3).copyWith(libraries: [band.uid]));
    bach();
    expect(score(3).composer, 'Bach');
  });

  test('tags merge, and a new name has no comma where that splits it', () {
    lib.mergeValues(_my, ValueKind.tags, ['Xmas'], 'Christmas, 2026');
    expect(score(3).tags, ['Church', 'Christmas, 2026']);
    lib.mergeValues(_my, ValueKind.composers, ['Bach'], ' Bach, J. S. ');
    expect(score(3).composers, ['Bach J. S.']);
    expect(lib.mergeValues(_my, ValueKind.tags, ['None'], 'Any'), isNull);
    expect(lib.mergeValues(_my, ValueKind.tags, ['Church'], ' '), isNull);
  });

  test('a later merge of the kept name is undone first', () {
    final merges = ValueMerges.shared;
    final first = lib.mergeValues(_my, ValueKind.tags, ['Xmas'], 'Noel')!;
    expect(merges.isCovered(first), isFalse);
    final second = lib.mergeValues(_my, ValueKind.tags, ['Noel'], 'Christmas')!;
    expect(merges.isCovered(first), isTrue);
    expect(merges.isCovered(second), isFalse);
    lib
      ..undoMerge(second)
      ..undoMerge(first);
    expect(score(0).tags, ['Xmas']);
  });

  test('merges and “not the same” read back as saved', () {
    final m = bach();
    final back = ValueMerge.fromJson(m.toJson())!;
    expect(back.toJson(), m.toJson());
    final a = ValueMerges.shared.setApart(ValueKind.tags, ['a', 'b']);
    expect(ValueMerges.shared.areApart(ValueKind.tags, 'b', 'a'), isTrue);
    expect(ValueMerges.shared.areApart(ValueKind.genres, 'b', 'a'), isFalse);
    ValueMerges.shared.askAgain(a);
    expect(ValueMerges.shared.areApart(ValueKind.tags, 'b', 'a'), isFalse);
  });
}
