import 'dart:io';

import 'package:encore_sheets/core/sample_data/sample_library.dart';
import 'package:encore_sheets/core/storage/app_storage.dart';
import 'package:encore_sheets/features/setlists/setlist_editor_model.dart';
import 'package:flutter_test/flutter_test.dart';

/// Ids in order, null for an empty slot.
List<int?> _ids(SetlistEditorModel m) => [for (final e in m.entries) e.scoreId];

void main() {
  final grade3 = sampleSetlists.firstWhere((l) => l.id == 'grade3');

  test('Title order sorts scores and keeps empty slots last', () {
    final m = SetlistEditorModel(
      setlist: grade3.copyWith(placeholders: [(index: 0, note: 'Hymn')]),
    );
    final undo = m.applyOrder(PlayOrder.title);
    final titles = [for (final e in m.entries) e.score?.title];
    expect(titles.last, isNull);
    final named = titles.whereType<String>().toList();
    expect(named, [...named]..sort());
    expect(m.playOrder, PlayOrder.title);
    undo();
    expect(_ids(m), [null, 1, 7, 8, 9]);
    expect(m.playOrder, PlayOrder.manual);
  });

  test('Least recently played puts the oldest first', () {
    final m = SetlistEditorModel(setlist: grade3)
      ..applyOrder(PlayOrder.leastRecent);
    expect(m.toSetlist().scoreIds, [9, 8, 7, 1]);
  });

  test('a piece read in a setlist counts as played', () async {
    final dir = await Directory.systemTemp.createTemp('editor_model_test');
    await AppStorage.init(dir: dir);
    addTearDown(() async {
      AppStorage.reset();
      await dir.delete(recursive: true);
    });
    Library.shared.opened(9, recent: false);
    final m = SetlistEditorModel(setlist: grade3)
      ..applyOrder(PlayOrder.leastRecent);
    expect(m.toSetlist().scoreIds, [8, 7, 1, 9]);
  });

  test('reordering by hand switches back to Manual', () {
    final m = SetlistEditorModel(setlist: grade3)
      ..applyOrder(PlayOrder.title)
      ..reorder(0, 3);
    expect(m.playOrder, PlayOrder.manual);
  });

  test('toSetlist defaults the name and meta', () {
    final l = (SetlistEditorModel()..add(3)).toSetlist();
    expect(l.name, 'Untitled setlist');
    expect(l.meta, 'Setlist');
    expect(l.scoreIds, [3]);
  });

  test('a slot waiting for a synced score keeps waiting as it moves', () {
    final m = SetlistEditorModel(
      setlist: grade3.copyWith(
        placeholders: [(index: 1, note: 'Aria')],
        waiting: {1: 'uid-aria'},
      ),
    );
    expect(_ids(m), [1, null, 7, 8, 9]);
    m.add(2, index: 0);
    expect(m.toSetlist().placeholders, [(index: 2, note: 'Aria')]);
    expect(m.toSetlist().waiting, {2: 'uid-aria'});
    m.reorder(2, 4);
    expect(m.toSetlist().waiting, {4: 'uid-aria'});
    m.remove(m.entries[4].key);
    expect(m.toSetlist().waiting, isEmpty);
  });

  group('where scores go in', () {
    test('starts at the bottom and stays there', () {
      final m = SetlistEditorModel(setlist: grade3)
        ..add(2)
        ..add(3);
      expect(_ids(m), [1, 7, 8, 9, 2, 3]);
      expect(m.spot, 6);
    });

    test('moved, scores added in a row keep their order', () {
      final m = SetlistEditorModel(setlist: grade3)
        ..moveSpot(0)
        ..add(2)
        ..add(3);
      expect(_ids(m), [2, 3, 1, 7, 8, 9]);
      expect(m.spot, 2);
    });

    test('stays put when a row is selected, moved, removed or dropped in', () {
      final m = SetlistEditorModel(setlist: grade3)..moveSpot(2);
      m.select(m.entries.first.key);
      expect(m.spot, 2);
      // Rows as listed with the line: 1 7 | 8 9. The 7, above the line,
      // goes to the end.
      m.reorderWithSpot(1, 4);
      expect(_ids(m), [1, 8, 9, 7]);
      expect(m.spot, 1);
      m.remove(m.entries.first.key);
      expect(_ids(m), [8, 9, 7]);
      expect(m.spot, 0);
      m.add(2, index: 3);
      expect(_ids(m), [8, 9, 7, 2]);
      expect(m.spot, 0);
    });

    test('drags like a row, leaving the order alone', () {
      final m = SetlistEditorModel(setlist: grade3)
        ..applyOrder(PlayOrder.title);
      final before = _ids(m);
      m.reorderWithSpot(4, 1);
      expect(m.spot, 1);
      expect(_ids(m), before);
      expect(m.playOrder, PlayOrder.title);
    });
  });

  test('finds, counts and takes out scores by id', () {
    final m = SetlistEditorModel(setlist: grade3);
    expect(m.positionOf(7), 2);
    expect(m.positionOf(42), isNull);
    // The sample scores have no durations set, so there's no total.
    expect(m.seconds, isNull);
    m.removeScore(7);
    expect(m.positionOf(7), isNull);
    expect(m.toSetlist().scoreIds, [1, 8, 9]);
  });

  test('folders are counted across setlists, fullest first', () {
    const lists = [
      Setlist(id: 'a', name: 'A', meta: '', scoreIds: [], folder: 'Gigs'),
      Setlist(id: 'b', name: 'B', meta: '', scoreIds: [], folder: 'Church'),
      Setlist(id: 'c', name: 'C', meta: '', scoreIds: [], folder: 'church '),
      Setlist(id: 'd', name: 'D', meta: '', scoreIds: []),
    ];
    expect(setlistFolders(lists), {'Church': 2, 'Gigs': 1});
  });

  test('title order sets case and accents aside', () {
    final lib = Library.shared = Library.sample();
    for (final (i, t) in ['zebra', 'Yellow', 'apple', 'Étude'].indexed) {
      lib.add(Score(id: 900 + i, title: t));
    }
    final m = SetlistEditorModel(
      setlist: const Setlist(
        id: 'a',
        name: 'x',
        meta: '',
        scoreIds: [900, 901, 902, 903],
      ),
    )..applyOrder(PlayOrder.title);
    expect(
      [for (final e in m.entries) e.score!.title],
      ['apple', 'Étude', 'Yellow', 'zebra'],
    );
  });

  test('Undo of a sort keeps scores added since, and not removed ones', () {
    final m = SetlistEditorModel(setlist: grade3);
    expect(_ids(m), [1, 7, 8, 9]);
    final undo = m.applyOrder(PlayOrder.leastRecent);
    m
      ..add(3)
      ..remove(m.entries.firstWhere((e) => e.scoreId == 7).key);
    undo();
    expect(_ids(m), [1, 3, 8, 9]);
    expect(m.playOrder, PlayOrder.manual);
  });
}
