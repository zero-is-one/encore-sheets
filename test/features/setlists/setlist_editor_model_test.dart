import 'package:encore_sheets/core/sample_data/sample_library.dart';
import 'package:encore_sheets/features/setlists/setlist_editor_model.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final grade3 = sampleSetlists.firstWhere((l) => l.id == 'grade3');

  test('formats durations as m:ss', () {
    expect(formatDuration(190), '3:10');
    expect(formatDuration(65), '1:05');
  });

  test('Title order sorts scores and keeps placeholders last', () {
    final m = SetlistEditorModel(setlist: grade3)..addPlaceholder();
    m.applyOrder(PlayOrder.title);
    final titles = [for (final e in m.entries) e.score?.title];
    expect(titles.last, isNull);
    final named = titles.whereType<String>().toList();
    expect(named, [...named]..sort());
    expect(m.playOrder, PlayOrder.title);
  });

  test('Least recently played puts the oldest first', () {
    final m = SetlistEditorModel(setlist: grade3)
      ..applyOrder(PlayOrder.leastRecent);
    expect(m.toSetlist().scoreIds, [9, 8, 7, 1]);
  });

  test('reordering by hand switches back to Manual', () {
    final m = SetlistEditorModel(setlist: grade3)
      ..applyOrder(PlayOrder.title)
      ..reorder(0, 3);
    expect(m.playOrder, PlayOrder.manual);
  });

  test('toSetlist skips placeholders and defaults meta', () {
    final m = SetlistEditorModel()
      ..addPlaceholder(note: 'Hymn TBC')
      ..add(3);
    final l = m.toSetlist();
    expect(l.name, 'Untitled setlist');
    expect(l.meta, 'Setlist');
    expect(l.scoreIds, [3]);
  });

  test('finds, counts and takes out scores by id', () {
    final m = SetlistEditorModel(setlist: grade3)..addPlaceholder();
    expect(m.positionOf(7), 2);
    expect(m.positionOf(42), isNull);
    expect(
      m.seconds,
      [for (final id in [1, 7, 8, 9]) scoreSeconds(scoreById(id))].reduce(
        (a, b) => a + b,
      ),
    );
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
}
