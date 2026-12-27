import 'package:encore_sheets/core/l10n/l10n.dart';
import 'package:encore_sheets/core/sample_data/sample_library.dart';
import 'package:encore_sheets/core/values/value_vocab.dart';
import 'package:encore_sheets/features/reader/browse/filters/filter_choices.dart';
import 'package:encore_sheets/features/reader/browse/filters/filter_list_picker.dart';
import 'package:encore_sheets/features/reader/browse/filters/level_choices.dart';
import 'package:encore_sheets/features/reader/browse/filters/score_filter_drawer.dart';
import 'package:encore_sheets/features/reader/browse/filters/score_filters.dart';
import 'package:encore_sheets/features/reader/browse/filters/setlist_filters.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../helpers/localized_app.dart';

final _now = DateTime(2026, 12, 1);

Score _score({
  String era = '',
  String composer = '',
  List<String> tags = const [],
  int difficulty = 0,
  int rating = 0,
  Map<String, List<String>> categories = const {},
}) => Score(
  id: 1,
  title: 'T',
  era: era,
  composer: composer,
  tags: tags,
  difficulty: difficulty,
  rating: rating,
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

  test('All Libraries joins values that libraries spell differently', () {
    final lib = Library.shared = Library.sample();
    addTearDown(() => Library.shared = Library.sample());
    final band = lib.addLibrary('Band');
    lib.switchLibrary('');
    final uids = [
      for (final (l, v) in [
        (lib.libraries.first.uid, 'Flûte'),
        (band.uid, 'flute'),
      ])
        () {
          final uid = lib.addCategory(l, 'Instrument')!.uid;
          lib.addCategoryValue(l, uid, v);
          return uid;
        }(),
    ];
    final [a, b, both, ...] = lib.scores;
    lib.updateAll([
      a.copyWith(
        categories: {
          uids[0]: ['Flûte'],
        },
      ),
      b.copyWith(
        categories: {
          uids[1]: ['flute'],
        },
      ),
      both.copyWith(
        categories: {
          uids[0]: ['Flûte'],
          uids[1]: ['flute'],
        },
      ),
    ]);
    final f = toggledInCategory(ScoreFilters.none, uids[0], 'Flûte');
    expect(
      {
        for (final s in lib.scores)
          if (f.matches(s, now: _now)) s.id,
      },
      {a.id, b.id, both.id},
    );
    expect(lib.categoryValuesOf(lib.byId(both.id), uids[0]), ['Flûte']);
    final section = scoreFilterSections(
      l10n: lookupAppLocalizations(const Locale('en')),
      scores: lib.scores,
      filters: f,
      onChange: (_) {},
      categories: lib.visibleCategories,
    ).whereType<FilterSection>().singleWhere((s) => s.title == 'Instrument');
    final choices = section.child as FilterChoices<String>;
    expect(choices.options, [('Flûte', 'Flûte')]);
    expect(choices.counts, {'Flûte': 3});
  });

  testWidgets('searching a long checklist ignores accents', (tester) async {
    GoogleFonts.config.allowRuntimeFetching = false;
    await tester.pumpWidget(
      LocalizedApp(
        home: Scaffold(
          body: FilterListPicker(
            options: const [('d', 'Dvořák'), ('b', 'Bach')],
            selected: const {},
            onToggle: (_) {},
          ),
        ),
      ),
    );
    await tester.tap(find.text('Any'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'dvorak');
    await tester.pumpAndSettle();
    expect(find.text('Dvořák'), findsOneWidget);
    expect(find.text('Bach'), findsNothing);
  });

  test('ratings match exactly, any of those picked', () {
    const f = ScoreFilters(ratings: {1, 2});
    expect(f.isEmpty, isFalse);
    expect(f.matches(_score(rating: 1), now: _now), isTrue);
    expect(f.matches(_score(rating: 2), now: _now), isTrue);
    expect(f.matches(_score(rating: 3), now: _now), isFalse);
    // Not rated.
    expect(f.matches(_score(), now: _now), isFalse);
  });

  testWidgets('fields and categories have Edit; levels fit on one line', (
    tester,
  ) async {
    GoogleFonts.config.allowRuntimeFetching = false;
    final lib = Library.shared = Library.sample();
    addTearDown(() => Library.shared = Library.sample());
    final home = lib.libraries.first.uid;
    final uid = lib.addCategory(home, 'Performance level')!.uid;
    lib.addCategoryValue(home, uid, 'Beginner');
    lib.updateAll([
      lib.scores.first.copyWith(
        categories: {
          uid: ['Beginner'],
        },
      ),
    ]);
    final opened = <Object?>[];
    var filters = ScoreFilters.none;
    // The panel's 360, less its padding and edge.
    await tester.pumpWidget(
      LocalizedApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: Center(
              child: SizedBox(
                width: 327,
                child: Column(
                  children: scoreFilterSections(
                    l10n: lookupAppLocalizations(const Locale('en')),
                    scores: lib.scores,
                    filters: filters,
                    onChange: (f) => filters = f,
                    categories: lib.visibleCategories,
                    onEdit: ({field, category}) =>
                        opened.add(field ?? category),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    for (var i = 0; i < 4; i++) {
      await tester.ensureVisible(find.text('Edit').at(i));
      await tester.tap(find.text('Edit').at(i));
    }
    await tester.ensureVisible(find.text('Add categories…'));
    await tester.tap(find.text('Add categories…'));
    expect(opened, [
      ValueKind.genres,
      ValueKind.composers,
      uid,
      ValueKind.tags,
      null,
    ]);

    for (final type in [DifficultyChoices, RatingChoices]) {
      expect(tester.getSize(find.byType(type)).height, 32);
    }
    await tester.ensureVisible(find.text('★ 2'));
    await tester.tap(find.text('★ 2'));
    expect(filters.ratings, {2});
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
    expect(f.copyWith(ratings: {2}).justAdded, {1});
    expect(f.copyWith(clearJustAdded: true).isEmpty, isTrue);
  });
}
