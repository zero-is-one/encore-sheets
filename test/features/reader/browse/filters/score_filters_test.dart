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
  int? seconds,
  bool annotated = false,
  DateTime? openedAt,
}) => Score(
  id: 1,
  title: 'T',
  era: era,
  composer: composer,
  tags: tags,
  difficulty: difficulty,
  rating: rating,
  seconds: seconds,
  annotated: annotated,
  openedAt: openedAt,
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

  test('tags match any of a score’s tags', () {
    const f = ScoreFilters(tags: {'Recital'});
    expect(f.matches(_score(tags: ['Gig', 'Recital']), now: _now), isTrue);
    expect(f.matches(_score(tags: ['Recital']), now: _now), isTrue);
    expect(f.matches(_score(tags: ['Sunday']), now: _now), isFalse);
  });

  test('each tag group narrows like a filter of its own', () {
    var f = toggledInGroup(ScoreFilters.none, 'instrument', 'Piano');
    f = toggledInGroup(f, 'instrument', 'Violin');
    f = toggledInGroup(f, 'occasion', 'Wedding');
    expect(f.isEmpty, isFalse);
    bool match(List<String> tags) => f.matches(_score(tags: tags), now: _now);
    expect(match(['Violin', 'Wedding']), isTrue);
    expect(match(['Piano', 'Wedding', 'memorized']), isTrue);
    expect(match(['Piano']), isFalse);
    expect(match(['Wedding']), isFalse);
    f = toggledInGroup(toggledInGroup(f, 'occasion', 'Wedding'), 'x', 'y');
    f = toggledInGroup(f, 'x', 'y');
    expect(match(['Piano']), isTrue);
    expect(
      toggledInGroup(
        toggledInGroup(ScoreFilters.none, 'g', 'a'),
        'g',
        'a',
      ).isEmpty,
      isTrue,
    );
  });

  test('rating is a minimum, length a band', () {
    const f = ScoreFilters(minRating: 4, length: LengthFilter.upTo(5));
    expect(f.matches(_score(rating: 4, seconds: 300), now: _now), isTrue);
    expect(f.matches(_score(rating: 3, seconds: 300), now: _now), isFalse);
    expect(f.matches(_score(rating: 5, seconds: 400), now: _now), isFalse);
    expect(const LengthFilter.over(10).contains(10), isFalse);
    expect(const LengthFilter.over(10).contains(11), isTrue);
  });

  test('a custom length range includes both ends', () {
    final r = LengthFilter.between(12, 4);
    expect((r.min, r.max), (4, 12));
    expect(r.contains(3), isFalse);
    expect(r.contains(4), isTrue);
    expect(r.contains(12), isTrue);
    expect(r.contains(13), isFalse);
    expect(r, LengthFilter.between(4, 12));
    expect(r == const LengthFilter.upTo(12), isFalse);
  });

  test('statuses must all hold', () {
    const f = ScoreFilters(
      status: {ScoreStatus.annotated, ScoreStatus.notPlayedRecently},
    );
    final old = _now.subtract(const Duration(days: 40));
    final recent = _now.subtract(const Duration(days: 3));
    expect(f.matches(_score(annotated: true, openedAt: old), now: _now), true);
    expect(f.matches(_score(annotated: true), now: _now), isTrue);
    expect(
      f.matches(_score(annotated: true, openedAt: recent), now: _now),
      isFalse,
    );
    expect(f.matches(_score(openedAt: old), now: _now), isFalse);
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
}
