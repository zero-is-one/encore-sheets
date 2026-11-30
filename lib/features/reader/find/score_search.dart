import 'package:material_ui/material_ui.dart';

import '../marks/score_marks.dart';

/// Where a match was found.
enum FindSource {
  text('Text'),
  annotation('Annotation'),
  bookmark('Bookmark');

  const FindSource(this.label);
  final String label;
}

/// One match: its 0-based [page], [source], the words around it, and
/// roughly where it sits on the page (fractions), for the outline.
typedef FindHit = ({int page, FindSource source, String snippet, Rect at});

/// Sample words on the test score's pages, with where each sits. Stands
/// in for the PDF's text until the PDF package is chosen.
const _sampleWords = <({int page, FindSource source, String text, Rect at})>[
  (
    page: 0,
    source: FindSource.text,
    text: 'Minuet I',
    at: Rect.fromLTWH(0.36, 0.06, 0.28, 0.04),
  ),
  (
    page: 0,
    source: FindSource.text,
    text: 'Allegretto',
    at: Rect.fromLTWH(0.08, 0.12, 0.2, 0.03),
  ),
  (
    page: 0,
    source: FindSource.annotation,
    text: 'Lesson 3 — memorize A section',
    at: Rect.fromLTWH(0.07, 0.02, 0.45, 0.035),
  ),
  (
    page: 0,
    source: FindSource.annotation,
    text: 'lighter LH',
    at: Rect.fromLTWH(0.585, 0.265, 0.2, 0.035),
  ),
  (
    page: 0,
    source: FindSource.annotation,
    text: 'rit.',
    at: Rect.fromLTWH(0.8, 0.572, 0.07, 0.04),
  ),
  (
    page: 1,
    source: FindSource.text,
    text: 'Fine',
    at: Rect.fromLTWH(0.82, 0.88, 0.1, 0.035),
  ),
  (
    page: 2,
    source: FindSource.text,
    text: 'Minuet II · Trio',
    at: Rect.fromLTWH(0.33, 0.06, 0.34, 0.04),
  ),
  (
    page: 2,
    source: FindSource.text,
    text: 'B',
    at: Rect.fromLTWH(0.06, 0.48, 0.05, 0.04),
  ),
  (
    page: 3,
    source: FindSource.text,
    text: 'Da capo al Fine',
    at: Rect.fromLTWH(0.66, 0.9, 0.26, 0.035),
  ),
  (
    page: 3,
    source: FindSource.text,
    text: 'Coda',
    at: Rect.fromLTWH(0.08, 0.55, 0.12, 0.04),
  ),
];

/// Matches for [query] in the score's text, its annotations and its
/// bookmarks ([marks]), in page order. Case doesn't matter.
List<FindHit> findInScore(String query, ScoreMarks marks) {
  final q = query.trim().toLowerCase();
  if (q.isEmpty) return const [];
  final hits = <FindHit>[
    for (final w in _sampleWords)
      if (w.text.toLowerCase().contains(q))
        (page: w.page, source: w.source, snippet: w.text, at: w.at),
    for (final b in marks.bookmarks)
      if (b.title.toLowerCase().contains(q))
        (
          page: b.start,
          source: FindSource.bookmark,
          snippet: b.title,
          at: const Rect.fromLTWH(0.04, 0.02, 0.92, 0.06),
        ),
  ]..sort((a, b) => a.page.compareTo(b.page));
  return hits;
}
