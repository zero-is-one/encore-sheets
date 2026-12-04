import 'package:encore_sheets/core/sample_data/sample_library.dart';
import 'package:encore_sheets/features/reader/browse/browse_models.dart';
import 'package:encore_sheets/features/reader/browse/score_sort.dart';
import 'package:encore_sheets/features/reader/browse/setlist_sort.dart';
import 'package:flutter_test/flutter_test.dart';

List<String> _scores(List<Score> list, ScoreSort sort) {
  final sorted = [...list];
  sortScores(sorted, sort);
  return [for (final s in sorted) s.title];
}

Setlist _setlist(
  String name, {
  String folder = '',
  DateTime? played,
  DateTime? added,
  DateTime? edited,
}) => Setlist(
  id: name,
  name: name,
  meta: '',
  scoreIds: const [],
  folder: folder,
  playedAt: played,
  addedAt: added,
  updatedAt: edited,
);

List<String> _setlists(
  List<Setlist> list,
  SetlistSort sort, {
  bool? ascending,
}) => [
  for (final l in sortSetlists(
    list,
    sort: sort,
    ascending: ascending ?? sort.startsAscending,
  ))
    l.name,
];

void main() {
  final day = DateTime(2026, 1, 1);
  DateTime at(int d) => day.add(Duration(days: d));

  group('scores', () {
    test('recently added and edited: newest first, undated last', () {
      final list = [
        Score(id: 1, title: 'Old', addedAt: at(1)),
        const Score(id: 2, title: 'None'),
        Score(id: 3, title: 'New', addedAt: at(5), updatedAt: at(0)),
      ];
      expect(_scores(list, ScoreSort.added), ['New', 'Old', 'None']);
      // Edited falls back to added when a score was never changed.
      expect(_scores(list, ScoreSort.edited), ['Old', 'New', 'None']);
    });

    test('rating: most stars first; difficulty: easiest first; unset last', () {
      final list = [
        const Score(id: 1, title: 'A', rating: 3, difficulty: 3),
        const Score(id: 2, title: 'B'),
        const Score(id: 3, title: 'C', rating: 5, difficulty: 1),
      ];
      expect(_scores(list, ScoreSort.rating), ['C', 'A', 'B']);
      expect(_scores(list, ScoreSort.difficulty), ['C', 'A', 'B']);
    });

    test('key: C to B, major before minor, none last', () {
      final list = [
        const Score(id: 1, title: 'None'),
        const Score(id: 2, title: 'Bb', keySignature: 'B♭ major'),
        const Score(id: 3, title: 'Am', keySignature: 'A minor'),
        const Score(id: 4, title: 'C', keySignature: 'C major'),
        const Score(id: 5, title: 'A', keySignature: 'A major'),
        const Score(id: 6, title: 'Odd', keySignature: 'Modal'),
      ];
      expect(_scores(list, ScoreSort.key), [
        'C',
        'A',
        'Am',
        'Bb',
        'Odd',
        'None',
      ]);
    });

    test('keyRank reads flats, sharps and minor spellings', () {
      expect(keyRank('Bb'), keyRank('B♭ major'));
      expect(keyRank('A#'), keyRank('B♭'));
      expect(keyRank('F#m'), keyRank('F♯ minor'));
      expect(keyRank('B major'), 22);
      expect(keyRank('Modal'), isNull);
    });
  });

  group('setlists', () {
    final list = [
      _setlist('Bravo', folder: 'Gigs', played: at(3), added: at(1)),
      _setlist('alpha', added: at(4), edited: at(9)),
      _setlist('Charlie', folder: 'Church', played: at(7)),
    ];

    test('name: A to Z, flipped Z to A', () {
      expect(_setlists(list, SetlistSort.name), ['alpha', 'Bravo', 'Charlie']);
      expect(_setlists(list, SetlistSort.name, ascending: false), [
        'Charlie',
        'Bravo',
        'alpha',
      ]);
    });

    test('dates start newest first; missing ones stay last', () {
      expect(_setlists(list, SetlistSort.played), [
        'Charlie',
        'Bravo',
        'alpha',
      ]);
      expect(_setlists(list, SetlistSort.played, ascending: true), [
        'Bravo',
        'Charlie',
        'alpha',
      ]);
      expect(_setlists(list, SetlistSort.added), ['alpha', 'Bravo', 'Charlie']);
      expect(_setlists(list, SetlistSort.edited), [
        'alpha',
        'Bravo',
        'Charlie',
      ]);
    });

    test('folder: A to Z, no folder last', () {
      expect(_setlists(list, SetlistSort.folder), [
        'Charlie',
        'Bravo',
        'alpha',
      ]);
    });

    test('picking a sort starts it in its own direction', () {
      final view = SetlistBrowse()..ascending = false;
      view.sortBy(SetlistSort.name);
      expect(view.ascending, isTrue);
      view.sortBy(SetlistSort.played);
      expect(view.ascending, isFalse);
    });
  });
}
