import 'package:encore_sheets/core/models/score.dart';
import 'package:encore_sheets/core/models/setlist.dart';
import 'package:encore_sheets/features/reader/browse/filters/score_filters.dart';
import 'package:encore_sheets/features/reader/browse/filters/setlist_filters.dart';
import 'package:flutter_test/flutter_test.dart';

final _now = DateTime(2026, 12, 1);

Score _score({
  String era = '',
  String composer = '',
  List<String> tags = const [],
  int difficulty = 0,
  int rating = 0,
  int pages = 1,
  Map<String, List<String>> categories = const {},
}) => Score(
  id: 1,
  title: 'T',
  era: era,
  composer: composer,
  tags: tags,
  difficulty: difficulty,
  rating: rating,
  pages: pages,
  categories: categories,
);

void main() {
  test('no filters match everything', () {
    expect(ScoreFilters.none.isEmpty, isTrue);
    expect(ScoreFilters.none.matches(_score(), now: _now), isTrue);
  });

  test('values in a group widen, groups narrow', () {
    const f = ScoreFilters(genres: {'Baroque', 'Romantic'}, difficulties: {1});
    expect(f.matches(_score(era: 'Romantic', difficulty: 1), now: _now), true);
    expect(f.matches(_score(era: 'Romantic', difficulty: 2), now: _now), false);
    expect(f.matches(_score(era: 'Jazz', difficulty: 1), now: _now), false);
  });

  test('genres and composers match any of a score’s', () {
    final s = _score(era: 'Baroque, Sacred', composer: 'Rodgers, Hammerstein');
    bool match(ScoreFilters f) => f.matches(s, now: _now);
    expect(match(const ScoreFilters(genres: {'Sacred'})), isTrue);
    expect(match(const ScoreFilters(genres: {'Jazz'})), isFalse);
    expect(match(const ScoreFilters(composers: {'Hammerstein'})), isTrue);
    expect(match(const ScoreFilters(composers: {'Bach'})), isFalse);
  });

  test('tags match any of a score’s tags', () {
    const f = ScoreFilters(tags: {'Recital'});
    expect(f.matches(_score(tags: ['Gig', 'Recital']), now: _now), isTrue);
    expect(f.matches(_score(tags: ['Recital']), now: _now), isTrue);
    expect(f.matches(_score(tags: ['Sunday']), now: _now), isFalse);
  });

  test('each category narrows like a filter of its own', () {
    var f = toggledInCategory(ScoreFilters.none, 'instrument', 'Piano');
    f = toggledInCategory(f, 'instrument', 'Violin');
    f = toggledInCategory(f, 'occasion', 'Wedding');
    expect(f.isEmpty, isFalse);
    bool match(Map<String, List<String>> categories) =>
        f.matches(_score(categories: categories), now: _now);
    expect(
      match({
        'instrument': ['Violin'],
        'occasion': ['Wedding'],
      }),
      isTrue,
    );
    expect(
      match({
        'instrument': ['Piano', 'Tuba'],
        'occasion': ['Wedding'],
      }),
      isTrue,
    );
    expect(
      match({
        'instrument': ['Piano'],
      }),
      isFalse,
    );
    expect(
      match({
        'occasion': ['Wedding'],
      }),
      isFalse,
    );
    // A value in another category doesn't count.
    expect(
      match({
        'instrument': ['Wedding'],
        'occasion': ['Piano'],
      }),
      isFalse,
    );
    f = toggledInCategory(
      toggledInCategory(f, 'occasion', 'Wedding'),
      'x',
      'y',
    );
    f = toggledInCategory(f, 'x', 'y');
    expect(
      match({
        'instrument': ['Piano'],
      }),
      isTrue,
    );
    expect(
      toggledInCategory(
        toggledInCategory(ScoreFilters.none, 'g', 'a'),
        'g',
        'a',
      ).isEmpty,
      isTrue,
    );
  });

  test('rating is a minimum, pages a band', () {
    const f = ScoreFilters(minRating: 4, pages: PagesFilter.upTo(5));
    expect(f.matches(_score(rating: 4, pages: 5), now: _now), isTrue);
    expect(f.matches(_score(rating: 3, pages: 5), now: _now), isFalse);
    expect(f.matches(_score(rating: 5, pages: 6), now: _now), isFalse);
    expect(const PagesFilter.over(10).contains(10), isFalse);
    expect(const PagesFilter.over(10).contains(11), isTrue);
  });

  test('a custom pages range includes both ends', () {
    final r = PagesFilter.between(12, 4);
    expect((r.min, r.max), (4, 12));
    expect(r.contains(3), isFalse);
    expect(r.contains(4), isTrue);
    expect(r.contains(12), isTrue);
    expect(r.contains(13), isFalse);
    expect(r, PagesFilter.between(4, 12));
    expect(r == const PagesFilter.upTo(12), isFalse);
  });

  test('toggled adds and removes', () {
    expect(toggled({1}, 2), {1, 2});
    expect(toggled({1, 2}, 2), {1});
  });

  group('setlist filters', () {
    Setlist list({
      String folder = '',
      DateTime? playedAt,
      bool perform = false,
    }) => Setlist(
      id: 'a',
      name: 'A',
      meta: '',
      scoreIds: const [],
      folder: folder,
      playedAt: playedAt,
      perform: perform,
    );

    test('folder and last played', () {
      const f = SetlistFilters(
        folders: {'Church'},
        played: {SetlistPlayed.thisWeek, SetlistPlayed.never},
      );
      final week = _now.subtract(const Duration(days: 2));
      final month = _now.subtract(const Duration(days: 20));
      expect(f.matches(list(folder: 'Church'), now: _now), isTrue);
      expect(
        f.matches(
          list(folder: 'Church', playedAt: week),
          now: _now,
        ),
        true,
      );
      expect(
        f.matches(
          list(folder: 'Church', playedAt: month),
          now: _now,
        ),
        isFalse,
      );
      expect(f.matches(list(folder: 'Teaching'), now: _now), isFalse);
    });

    test('performance mode', () {
      const f = SetlistFilters(perform: true);
      expect(f.matches(list(perform: true), now: _now), isTrue);
      expect(f.matches(list(), now: _now), isFalse);
    });
  });

  test('Missing matches scores without any of the picked details', () {
    const f = ScoreFilters(missing: {MissingDetail.composer});
    expect(f.isEmpty, isFalse);
    expect(f.matches(_score(), now: _now), isTrue);
    expect(f.matches(_score(composer: 'Bach'), now: _now), isFalse);
    const either = ScoreFilters(
      missing: {MissingDetail.composer, MissingDetail.genre},
    );
    expect(either.matches(_score(composer: 'Bach'), now: _now), isTrue);
    expect(
      either.matches(
        _score(composer: 'Bach', era: 'Baroque'),
        now: _now,
      ),
      isFalse,
    );
  });

  test('Just added keeps to those scores until it is cleared', () {
    const f = ScoreFilters(justAdded: {1});
    expect(f.matches(_score(), now: _now), isTrue);
    expect(
      const ScoreFilters(justAdded: {2}).matches(_score(), now: _now),
      isFalse,
    );
    expect(f.copyWith(minRating: 2).justAdded, {1});
    expect(f.copyWith(clearJustAdded: true).isEmpty, isTrue);
  });
}
