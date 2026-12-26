import 'package:encore_sheets/core/models/score_section.dart';
import 'package:encore_sheets/features/sync/model/snapshot.dart';
import 'package:flutter_test/flutter_test.dart';

import 'sides.dart';

/// A bookmark and a piece over several pages, one of which is deleted here
/// and back after the sync, as the PDF there is later.
void main() {
  const doc = ScoreSection.document;
  const details = ScoreSection.details;

  /// Book "a" with [pages], since day [since]; bookmark "Coda" on its pages
  /// [coda], and piece "i" on [piece].
  Snapshot library(
    String file,
    List<String> pages, {
    required (int, int) coda,
    required (int, int) piece,
    int since = 1,
    int? recolored,
  }) => snap([
    score(
      'a',
      title: 'Book',
      pdfHash: file,
      pages: pages.length,
      ids: pages,
      parts: {
        details: {
          'title': 'Book',
          'marks': {
            'bookmarks': [
              {
                'title': 'Coda',
                'start': coda.$1,
                'end': coda.$2,
                if (recolored != null) 'color': 'red',
              },
              {
                'title': 'Waltz',
                'start': piece.$1,
                'end': piece.$2,
                'ownItem': true,
                'item': 'i',
              },
            ],
          },
        },
      },
      times: {doc: since, details: recolored ?? since},
    ),
    score(
      'i',
      title: 'Waltz',
      parent: 'a',
      from: piece.$1,
      to: piece.$2,
      times: {doc: since},
    ),
  ]);

  final base = library('old', ['p', 'q', 'r'], coda: (0, 1), piece: (0, 1));
  final longer = library(
    'more',
    ['p', 'q', 'r', 's'],
    coda: (0, 1),
    piece: (0, 1),
    since: 7,
  );

  void expectOn(Snapshot s, {required (int, int) coda, (int, int)? piece}) {
    expect(s.scores['a']!.pdf!.hash, 'more');
    final marks = detailsOf(s)['marks']! as Map;
    final at = {
      for (final b
          in (marks['bookmarks'] as List).cast<Map<Object?, Object?>>())
        b['title']: (b['start'], b['end']),
    };
    final (from, to) = piece ?? (0, 1);
    expect(at, {'Coda': coda, 'Waltz': (from, to)});
    final d = s.scores['i']!.sections[doc]!.data! as Map;
    expect(d['item'], {'parent': 'a', 'from': from, 'to': to});
    expect(d['pages'], to - from + 1);
  }

  Synced meet(Snapshot here) {
    final all = both(base);
    final r = sync(edited(all.here, here), edited(all.there, longer));
    expect(plan(r.here, r.there).changes, 0);
    return r;
  }

  final shorter = library(
    'less',
    ['q', 'r'],
    coda: (0, 0),
    piece: (0, 0),
    since: 5,
  );

  test('they get that page back', () {
    final r = meet(shorter);
    expectOn(r.here, coda: (0, 1));
    expectOn(r.there, coda: (0, 1));
  });

  test('also through a folder', () {
    final all = both(base);
    final one = sync(edited(all.here, shorter), all.there, folder: true);
    final two = sync(edited(all.here, longer), one.there, folder: true);
    final back = sync(one.here, two.there, folder: true);
    for (final s in [two.here, back.here, back.there]) {
      expectOn(s, coda: (0, 1));
    }
    expect(plan(back.here, back.there, folder: true).changes, 0);
  });

  for (final (day, recolored) in [('before', 3), ('after', 9)]) {
    test('also recolored $day that', () {
      final red = library(
        'less',
        ['q', 'r'],
        coda: (0, 0),
        piece: (0, 0),
        since: 5,
        recolored: recolored,
      );
      Object? color(Snapshot s) =>
          (((detailsOf(s)['marks']! as Map)['bookmarks'] as List).first
              as Map)['color'];
      final r = meet(red);
      final all = both(base);
      final one = sync(edited(all.here, red), all.there, folder: true);
      final two = sync(edited(all.here, longer), one.there, folder: true);
      final back = sync(one.here, two.there, folder: true);
      expect(plan(back.here, back.there, folder: true).changes, 0);
      for (final s in [r.here, r.there, two.here, back.here, back.there]) {
        expectOn(s, coda: (0, 1));
        expect(color(s), 'red');
      }
    });
  }

  test('but not when put on other pages here', () {
    final r = meet(
      library('less', ['q', 'r'], coda: (1, 1), piece: (0, 1), since: 5),
    );
    for (final s in [r.here, r.there]) {
      expectOn(s, coda: (2, 2), piece: (1, 2));
    }
  });
}
