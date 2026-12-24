import '../../../core/library/library.dart';
import '../../../core/models/score.dart';
import '../../../core/storage/db/search_db.dart';
import '../../../core/values/value_match.dart';
import 'tool_kit.dart';

/// Reading the library: scores (filtered, sorted, a page at a time), one
/// score in full, the values in use, categories, libraries, and which
/// pages' printed text holds some words.
abstract final class LibraryTools {
  static final all = [
    McpTool(
      name: 'list_scores',
      title: 'List scores',
      description:
          'Lists scores in the Encore Sheets library: id, title, composer, '
          'genre, key, pages, length in seconds (only when the user has set '
          'it), tags, categories, rating (1–5), difficulty (1–5), when last '
          'opened. Filters combine; use '
          'list_values and list_categories for the values in use. Results '
          'come a page at a time: pass offset to get the next.',
      properties: {
        'query': Schema.string(
          'Words to find in title, composer, genre, key, tags or category '
          'values',
        ),
        'composer': Schema.string('Composer (any of several)'),
        'genre': Schema.string('Genre or era'),
        'tag': Schema.string('A tag the score has'),
        'category': Schema.string('A category name, with value'),
        'value': Schema.string('A value of category'),
        'library': Schema.string('Library name (when there are several)'),
        'min_rating': Schema.integer('Lowest rating', min: 1, max: 5),
        'difficulty': Schema.integer('Difficulty', min: 1, max: 5),
        'not_opened_for_days': Schema.integer(
          'Only scores not opened in this many days (or never)',
          min: 1,
        ),
        'missing': {
          'type': 'string',
          'enum': ['composer', 'genre', 'key', 'tags', 'length'],
          'description': 'Only scores without this detail',
        },
        'include_items': {
          'type': 'boolean',
          'description':
              'Include pieces inside a book (made from its bookmarks). '
              'Default true.',
        },
        'sort': {
          'type': 'string',
          'enum': [
            'title',
            'composer',
            'recently_opened',
            'recently_added',
            'rating',
          ],
        },
        'offset': Schema.integer('Scores to skip', min: 0),
        'limit': Schema.integer('Default 200', min: 1, max: 500),
      },
      readOnly: true,
      run: (args, _) => _listScores(args),
    ),
    McpTool(
      name: 'get_score',
      title: 'Get score',
      description:
          'One score in full: its details, the pieces bookmarked inside it, '
          'and the setlists it is in.',
      properties: {'id': Schema.scoreId},
      required: ['id'],
      readOnly: true,
      run: (args, _) => _getScore(args),
    ),
    McpTool(
      name: 'list_values',
      title: 'List values',
      description:
          'The composers, genres, keys or tags used in the library, each '
          'with how many scores have it, most used first.',
      properties: {
        'field': {
          'type': 'string',
          'enum': ['composer', 'genre', 'key', 'tag'],
        },
      },
      required: ['field'],
      readOnly: true,
      run: (args, _) => _listValues(args),
    ),
    McpTool(
      name: 'list_categories',
      title: 'List categories',
      description:
          'Categories scores are sorted by (like Instrument: Piano, '
          'Violin), per library: their values and how many scores have '
          'each. single means a score has one value at most.',
      readOnly: true,
      run: (_, _) => _listCategories(),
    ),
    McpTool(
      name: 'list_libraries',
      title: 'List libraries',
      description:
          'The libraries (separate collections) and how many scores and '
          'setlists each holds. There is often just one.',
      readOnly: true,
      run: (_, _) => _listLibraries(),
    ),
    McpTool(
      name: 'search_text',
      title: 'Search printed text',
      description:
          'Finds the scores and pages whose printed text (lyrics, '
          'titles, performance notes) holds the words. Returns page '
          'numbers only, never the text. At least 3 letters.',
      properties: {
        'query': Schema.string('Words, as printed'),
        'limit': Schema.integer('Pages, default 40', min: 1, max: 200),
      },
      required: ['query'],
      readOnly: true,
      run: (args, _) => _searchText(args),
    ),
  ];

  static String _all(Score s) => foldValue(
    [
      s.title,
      s.composer,
      s.era,
      s.keySignature,
      ...s.tags,
      for (final v in categoriesByName(s).values) ...v,
    ].join(' '),
  );

  static Map<String, Object?> _listScores(Map<String, Object?> args) {
    final library = Library.shared;
    final words = foldValue(args.text('query') ?? '')
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty)
        .toList();
    final composer = args.text('composer');
    final genre = args.text('genre');
    final tag = args.text('tag');
    final category = args.text('category');
    final value = args.text('value');
    final libraryUid = switch (args.text('library')) {
      null || '' => null,
      final name =>
        library.libraries
                .where((l) => sameValue(libraryName(l), name))
                .firstOrNull
                ?.uid ??
            (throw ToolError('No library "$name". Use list_libraries.')),
    };
    final minRating = args.integer('min_rating', min: 1, max: 5);
    final difficulty = args.integer('difficulty', min: 1, max: 5);
    final idle = args.integer('not_opened_for_days', min: 1);
    final cutoff = idle == null
        ? null
        : DateTime.now().subtract(Duration(days: idle));
    final missing = args.text('missing');
    final items = args['include_items'] != false;
    bool has(List<String> values, String? want) =>
        want == null || values.any((v) => sameValue(v, want));
    bool inCategory(Score s) {
      if (category == null) return true;
      final values = [
        for (final e in categoriesByName(s).entries)
          if (sameValue(e.key, category)) ...e.value,
      ];
      return value == null ? values.isNotEmpty : has(values, value);
    }

    final found = [
      for (final s in library.scores)
        if ((items || !s.isItem) &&
            words.every(_all(s).contains) &&
            has(s.composers, composer) &&
            has(s.genres, genre) &&
            has(s.tags, tag) &&
            inCategory(s) &&
            (libraryUid == null ||
                library.hasOneLibrary ||
                library.showsIn(s, libraryUid)) &&
            (minRating == null || s.rating >= minRating) &&
            (difficulty == null || s.difficulty == difficulty) &&
            (cutoff == null || !(s.openedAt?.isAfter(cutoff) ?? false)) &&
            switch (missing) {
              'composer' => s.composer.isEmpty,
              'genre' => s.era.isEmpty,
              'key' => s.keySignature.isEmpty,
              'tags' => s.tags.isEmpty,
              'length' => s.seconds == null,
              _ => true,
            })
          s,
    ];
    final epoch = DateTime(1970);
    switch (args.text('sort')) {
      case 'title':
        found.sort(
          (a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()),
        );
      case 'composer':
        found.sort((a, b) => a.composerSurname.compareTo(b.composerSurname));
      case 'recently_added':
        found.sort(
          (a, b) => (b.addedAt ?? epoch).compareTo(a.addedAt ?? epoch),
        );
      case 'rating':
        found.sort((a, b) => b.rating.compareTo(a.rating));
      default: // The library keeps them most recently opened first.
    }
    final offset = args.integer('offset', min: 0) ?? 0;
    final limit = args.integer('limit', min: 1, max: 500) ?? 200;
    final page = found.skip(offset).take(limit).toList();
    return {
      'total': found.length,
      'offset': offset,
      if (offset + page.length < found.length)
        'next_offset': offset + page.length,
      'scores': [for (final s in page) scoreJson(s)],
    };
  }

  static Map<String, Object?> _getScore(Map<String, Object?> args) {
    final s = args.score('id', trashed: true);
    final library = Library.shared;
    return {
      ...scoreJson(s),
      'pieces_inside': [
        for (final i in library.itemsOf(s))
          {'id': i.id, 'title': i.title, 'first_page': i.from + 1},
      ],
      'in_setlists': [
        for (final l in library.setlists)
          if (l.scoreIds.contains(s.id)) {'id': l.id, 'name': l.name},
      ],
    };
  }

  static Map<String, Object?> _listValues(Map<String, Object?> args) => {
    'values': valueCounts(args.requiredText('field')),
  };

  /// The values of [field] (composer, genre, key or tag) in use, each
  /// with how many scores have it, most used first.
  static List<Map<String, Object?>> valueCounts(String field) {
    final counts = <String, int>{};
    final spelling = <String, String>{};
    for (final s in Library.shared.scores) {
      final values = switch (field) {
        'composer' => s.composers,
        'genre' => s.genres,
        'key' => [if (s.keySignature.isNotEmpty) s.keySignature],
        'tag' => s.tags,
        _ => throw ToolError('field must be composer, genre, key or tag'),
      };
      for (final v in values) {
        final k = foldValue(v);
        spelling[k] ??= v;
        counts[k] = (counts[k] ?? 0) + 1;
      }
    }
    final keys = counts.keys.toList()
      ..sort((a, b) => counts[b]!.compareTo(counts[a]!));
    return [
      for (final k in keys) {'value': spelling[k], 'scores': counts[k]},
    ];
  }

  static Map<String, Object?> _listCategories() {
    final library = Library.shared;
    return {
      'libraries': [
        for (final l in library.libraries)
          {
            'library': libraryName(l),
            'categories': [
              for (final c in l.categories)
                {
                  'name': c.name,
                  if (c.single) 'single': true,
                  'values': [
                    for (final v in c.values)
                      {
                        'value': v,
                        'scores': library.categoryCount(l.uid, c.uid, v),
                      },
                  ],
                },
            ],
          },
      ],
    };
  }

  static Map<String, Object?> _listLibraries() {
    final library = Library.shared;
    return {
      'libraries': [
        for (final l in library.libraries)
          {
            'name': libraryName(l),
            'scores': library.scoresInLibrary(l.uid).length,
            'setlists': library.hasOneLibrary
                ? library.setlists.length
                : library.setlists
                      .where((s) => library.setlistShowsIn(s, l.uid))
                      .length,
          },
      ],
    };
  }

  static Future<Map<String, Object?>> _searchText(
    Map<String, Object?> args,
  ) async {
    final query = args.requiredText('query');
    if (query.length < 3) throw ToolError('query needs 3 letters or more');
    final db = Library.database;
    if (db == null) throw ToolError('Text search isn’t available here');
    final hits = await db.searchPages(
      query,
      limit: args.integer('limit', min: 1, max: 200) ?? 40,
    );
    final pages = <int, List<int>>{};
    for (final h in hits) {
      (pages[h.scoreId] ??= []).add(h.page + 1);
    }
    return {
      'scores': [
        for (final MapEntry(key: id, value: p) in pages.entries)
          if (Library.shared.tryById(id) case final s?)
            {'id': s.id, 'title': s.title, 'pages': p..sort()},
      ],
    };
  }
}
