import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart' show debugPrint;

import 'library_db.dart';

/// A page whose printed text matched a search: its score, 0-based page,
/// and the words around the match, the match itself between [hitStart]
/// and [hitEnd].
typedef PageHit = ({int scoreId, int page, String snippet});

/// Marks around the matched words in [PageHit.snippet].
const hitStart = '\u0002';
const hitEnd = '\u0003';

/// Which of a score's fields a search looks in (a [scoreSearch] column).
enum SearchColumn { title, composer, era, tags }

/// The search indexes in the library's database: trigram indexes, so a
/// search finds text anywhere in a word, case and accents ignored:
///
/// - `score_search`: each score's title, composer, genre, and tags with
///   its category values (row id: the score's id), kept up to date by the
///   library as it saves;
/// - `page_text`: each page's printed text, filled in the background
///   (`page_text_state` says for which version of each score's PDF).
extension SearchDb on LibraryDb {
  static const schema = [
    'CREATE VIRTUAL TABLE IF NOT EXISTS score_search USING fts5('
        'title, composer, era, tags, '
        "tokenize = 'trigram remove_diacritics 1')",
    'CREATE VIRTUAL TABLE IF NOT EXISTS page_text USING fts5('
        'text, score_id UNINDEXED, page UNINDEXED, '
        "tokenize = 'trigram remove_diacritics 1')",
    'CREATE TABLE IF NOT EXISTS page_text_state ('
        'score_id INTEGER PRIMARY KEY, document TEXT NOT NULL)',
  ];

  Future<void> createSearchTables() async {
    for (final s in schema) {
      await customStatement(s);
    }
  }

  /// Empties the page text index, to be read again from the PDFs (its
  /// rows from before [pageRowId] can't be found by score).
  Future<void> resetPageText() async {
    for (final s in emptyPageText) {
      await customStatement(s);
    }
  }

  /// Makes the page text index anew, empty.
  static const emptyPageText = [
    'DROP TABLE IF EXISTS page_text',
    'DROP TABLE IF EXISTS page_text_state',
    ...schema,
  ];

  /// Makes both indexes anew, empty, also when damage keeps them from being
  /// dropped: they're forgotten, and the room they took is cleared after.
  Future<void> renewSearch() async {
    await transaction(() async {
      await customStatement('PRAGMA writable_schema = ON');
      try {
        await customStatement(
          "DELETE FROM sqlite_master WHERE name LIKE 'score_search%' "
          "OR name LIKE 'page_text%'",
        );
      } finally {
        await customStatement('PRAGMA writable_schema = RESET');
      }
      await createSearchTables();
    });
    try {
      await customStatement('VACUUM');
    } on Object catch (e) {
      debugPrint('Could not clear what the search indexes took: $e');
    }
  }

  // ── Scores ───────────────────────────────────────────────────────────

  /// Adds to [b]: index score [id]'s fields (again).
  static void putScoreSearch(
    Batch b,
    int id, {
    required String title,
    required String composer,
    required String era,
    required Iterable<String> tags,
  }) {
    b
      ..customStatement('DELETE FROM score_search WHERE rowid = ?', [id])
      ..customStatement(
        'INSERT INTO score_search (rowid, title, composer, era, tags) '
        'VALUES (?, ?, ?, ?, ?)',
        [id, title, composer, era, tags.join('\n')],
      );
  }

  /// Adds to [b]: forget scores [ids].
  static void dropScoreSearch(Batch b, Iterable<int> ids) {
    for (final id in ids) {
      b.customStatement('DELETE FROM score_search WHERE rowid = ?', [id]);
    }
  }

  /// Ids of the scores with [query] in any of [columns], best first (a
  /// title match before the rest). Queries under 3 letters are matched
  /// without the index: still quick, but case is only ignored for
  /// unaccented letters.
  Future<List<int>> searchScores(
    String query, {
    Set<SearchColumn> columns = const {...SearchColumn.values},
    int limit = 500,
  }) async {
    final q = query.trim();
    if (q.isEmpty || columns.isEmpty) return const [];
    final names = [for (final c in columns) c.name];
    final rows = q.length >= 3
        ? await customSelect(
            'SELECT rowid AS id FROM score_search '
            'WHERE score_search MATCH ? '
            r"ORDER BY (title LIKE ? ESCAPE '\') DESC, rank LIMIT ?",
            variables: [
              Variable('{${names.join(' ')}} : ${_phrase(q)}'),
              Variable('%${_like(q)}%'),
              Variable(limit),
            ],
            readsFrom: const {},
          ).get()
        : await customSelect(
            'SELECT rowid AS id FROM score_search WHERE '
            '${[for (final n in names) "$n LIKE ? ESCAPE '\\'"].join(' OR ')} '
            r"ORDER BY (title LIKE ? ESCAPE '\') DESC LIMIT ?",
            variables: [
              for (final _ in names) Variable('%${_like(q)}%'),
              Variable('${_like(q)}%'),
              Variable(limit),
            ],
            readsFrom: const {},
          ).get();
    return [for (final r in rows) r.read<int>('id')];
  }

  // ── Page text ────────────────────────────────────────────────────────

  /// Which version of each score's PDF its text was indexed from: score
  /// id → the date of its document part.
  Future<Map<int, String>> pageTextState() async {
    final rows = await customSelect(
      'SELECT score_id, document FROM page_text_state',
      readsFrom: const {},
    ).get();
    return {
      for (final r in rows) r.read<int>('score_id'): r.read<String>('document'),
    };
  }

  /// Puts score [id]'s printed text, a string per 0-based page, for the
  /// version of its PDF dated [document].
  Future<void> putPageText(int id, String document, List<String> pages) =>
      batch((b) {
        _deletePageText(b, id);
        for (final (p, text) in pages.indexed) {
          if (p >= maxPages) break;
          if (text.trim().isEmpty) continue;
          b.customStatement(
            'INSERT INTO page_text (rowid, text, score_id, page) '
            'VALUES (?, ?, ?, ?)',
            [pageRowId(id, p), text, id, p],
          );
        }
        b.customStatement(
          'INSERT OR REPLACE INTO page_text_state (score_id, document) '
          'VALUES (?, ?)',
          [id, document],
        );
      });

  Future<void> dropPageText(int id) => batch((b) {
    _deletePageText(b, id);
    b.customStatement('DELETE FROM page_text_state WHERE score_id = ?', [id]);
  });

  /// Pages indexed per score: a page's row id is its score's id times
  /// this, plus the page ([pageRowId]), so a score's pages are one range
  /// of row ids (`score_id` isn't indexed: deleting by it reads them all).
  static const maxPages = 1 << 20;

  static int pageRowId(int scoreId, int page) => scoreId * maxPages + page;

  static void _deletePageText(Batch b, int id) => b.customStatement(
    'DELETE FROM page_text WHERE rowid BETWEEN ? AND ?',
    [pageRowId(id, 0), pageRowId(id, maxPages - 1)],
  );

  /// Pages whose printed text holds [query] (3 letters or more), best
  /// first; only in the scores [among] (ids), if given.
  Future<List<PageHit>> searchPages(
    String query, {
    int limit = 40,
    Iterable<int>? among,
  }) async {
    final q = query.trim();
    if (q.length < 3) return const [];
    final rows = await customSelect(
      'SELECT score_id, page, '
      "snippet(page_text, 0, '$hitStart', '$hitEnd', '…', 10) AS s "
      'FROM page_text WHERE page_text MATCH ? '
      '${among == null ? '' : 'AND score_id IN (SELECT value FROM json_each(?)) '}'
      'ORDER BY rank LIMIT ?',
      variables: [
        Variable('text : ${_phrase(q)}'),
        if (among != null) Variable('[${among.join(',')}]'),
        Variable(limit),
      ],
      readsFrom: const {},
    ).get();
    return [
      for (final r in rows)
        (
          scoreId: r.read<int>('score_id'),
          page: r.read<int>('page'),
          snippet: r.read<String>('s'),
        ),
    ];
  }

  /// [q] as one FTS5 phrase.
  static String _phrase(String q) => '"${q.replaceAll('"', '""')}"';

  /// [q] for LIKE, its wildcards escaped.
  static String _like(String q) =>
      q.replaceAll(r'\', r'\\').replaceAll('%', r'\%').replaceAll('_', r'\_');
}
