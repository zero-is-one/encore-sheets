import 'package:encore_sheets/core/library/library.dart';
import 'package:encore_sheets/core/models/music_library.dart';
import 'package:encore_sheets/core/models/score.dart';
import 'package:encore_sheets/core/models/tag_group.dart';
import 'package:flutter_test/flutter_test.dart';

const _my = MusicLibrary.starterUid;

void main() {
  late Library lib;
  setUp(() => lib = Library.shared = Library.sample());

  test('a new group takes its tags out of other groups', () {
    final inst = lib.addTagGroup(_my, 'Instrument', tags: ['Piano'])!;
    final occ = lib.addTagGroup(_my, 'Occasion')!;
    expect(lib.visibleTagGroups.map((g) => g.name), ['Instrument', 'Occasion']);
    expect(lib.groupOfTag('piano')?.uid, inst.uid);
    // Each group gets its own color to start with.
    expect(occ.color, isNot(inst.color));

    lib.moveTag(_my, 'PIANO', occ.uid);
    expect(lib.tagGroupsOf(_my).first.tags, isEmpty);
    expect(lib.groupOfTag('Piano')?.uid, occ.uid);

    lib.moveTag(_my, 'Piano', null);
    expect(lib.groupOfTag('Piano'), isNull);
  });

  test('editing groups counts as an edit of the library', () {
    final before = lib.libraryByUid(_my)!.updatedAt;
    final g = lib.addTagGroup(_my, ' Book ')!;
    expect(g.name, 'Book');
    final at = lib.libraryByUid(_my)!.updatedAt;
    expect(at, isNotNull);
    expect(at, isNot(before));
    lib.editTagGroup(_my, g.uid, name: 'Songbook', color: 5);
    expect(lib.tagGroupsOf(_my).single.name, 'Songbook');
    expect(lib.tagGroupsOf(_my).single.color, 5);
    lib.deleteTagGroup(_my, g.uid);
    expect(lib.tagGroupsOf(_my), isEmpty);
  });

  test('groups survive saving and loading, and renaming the library', () {
    lib.addTagGroup(_my, 'Instrument', color: 3, tags: ['Piano', 'Violin']);
    lib.renameLibrary(_my, 'Home');
    final loaded = Library.fromJson(lib.toJson());
    final g = loaded.tagGroupsOf(_my).single;
    expect(g.name, 'Instrument');
    expect(g.color, 3);
    expect(g.tags, ['Piano', 'Violin']);
    // A library without groups saves as before.
    expect(
      const MusicLibrary(uid: 'x', name: 'X').toJson().containsKey('tagGroups'),
      isFalse,
    );
  });

  test('each library has its own groups; All Libraries merges by name', () {
    lib.addTagGroup(_my, 'Instrument', tags: ['Piano']);
    final band = lib.addLibrary('Band');
    expect(lib.tagGroupsLibrary?.uid, band.uid);
    expect(lib.visibleTagGroups, isEmpty);
    lib
      ..addTagGroup(band.uid, 'instrument', tags: ['Bass'])
      ..addTagGroup(band.uid, 'Set', tags: ['Opener']);
    expect(lib.visibleTagGroups.map((g) => g.name), ['instrument', 'Set']);

    lib.switchLibrary('');
    expect(lib.tagGroupsLibrary, isNull);
    final all = lib.visibleTagGroups;
    expect(all.map((g) => g.name), ['Instrument', 'Set']);
    expect(all.first.tags, ['Piano', 'Bass']);
  });

  test('a library lists the tags of its own scores only', () {
    final band = lib.addLibrary('Band');
    final s = lib.scores.first;
    lib
      ..update(s.copyWith(tags: ['Opener']))
      ..setScoresInLibrary([s.id], band.uid, on: true);
    final tags = {for (final x in lib.scoresInLibrary(band.uid)) ...x.tags};
    expect(tags, {'Opener'});
  });

  test('a group reads back from JSON as it was written', () {
    const g = TagGroup(uid: 'u', name: 'Occasion', color: 1, tags: ['Gig']);
    final back = tagGroupsFromJson([g.toJson()]).single;
    expect(back.uid, 'u');
    expect(back.name, 'Occasion');
    expect(back.color, 1);
    expect(back.has('gig'), isTrue);
    expect(tagGroupsFromJson(null), isEmpty);
  });

  test('moving a tag to the group it is in changes nothing', () {
    final g = lib.addTagGroup(_my, 'Instrument', tags: ['Piano'])!;
    final at = lib.libraryByUid(_my)!.updatedAt;
    lib.moveTag(_my, 'Piano', g.uid);
    expect(lib.libraryByUid(_my)!.updatedAt, at);
  });

  test('scores added in this library list their tags', () {
    lib.add(Score(id: lib.nextScoreId, title: 'New', tags: const ['Encore']));
    final tags = {for (final x in lib.scoresInLibrary(_my)) ...x.tags};
    expect(tags, contains('Encore'));
  });
}
