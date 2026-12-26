import 'package:encore_sheets/core/models/score_section.dart';
import 'package:encore_sheets/features/sync/model/snapshot.dart';
import 'package:encore_sheets/features/sync/model/sync_options.dart';
import 'package:encore_sheets/features/sync/model/sync_plan.dart';
import 'package:flutter_test/flutter_test.dart';

import 'sides.dart';

/// What's on a page goes where that page goes.
void main() {
  const doc = ScoreSection.document;
  const details = ScoreSection.details;
  const ink = ScoreSection.annotations;

  /// Score "a" with PDF [file], since day [since], whose pages are [pages];
  /// the rest from day [at].
  SideScore book(
    String file,
    List<String> pages, {
    int since = 1,
    int at = 1,
    String by = '',
    int? coda,
    Map<String, Object?>? marks,
    int marked = 1,
  }) => score(
    'a',
    title: 'Book',
    pdfHash: file,
    pages: pages.length,
    ids: pages,
    parts: {
      details: {
        'title': 'Book',
        'composer': by,
        'marks': {
          'bookmarks': [
            if (coda != null) {'title': 'Coda', 'start': coda},
          ],
        },
      },
      ink: marks,
    },
    times: {doc: since, details: at, ink: marked},
  );

  /// Piece "i" of it, that shows its page [page].
  SideScore piece(int page, {int since = 1, Map<String, Object?>? marks}) =>
      score(
        'i',
        title: 'Waltz',
        parent: 'a',
        from: page,
        parts: {ink: marks},
        times: {doc: since},
      );

  String fileOf(Snapshot s) => s.scores['a']!.pdf!.hash;
  int? codaOf(Snapshot s) {
    final all = (detailsOf(s)['marks']! as Map)['bookmarks'] as List;
    return all.isEmpty ? null : (all.single as Map)['start'] as int;
  }

  int pageOfPiece(Snapshot s) =>
      ((s.scores['i']!.sections[doc]!.data! as Map)['item'] as Map)['from']
          as int;

  const old = ['p', 'q'];
  // A page put in front.
  const longer = ['n', 'p', 'q'];

  Synced meet(Snapshot base, Snapshot here, Snapshot there) {
    final r = both(base);
    final out = sync(edited(r.here, here), edited(r.there, there));
    expect(plan(out.here, out.there).changes, 0);
    return out;
  }

  test('a page put in front here, a bookmark, a field and marks made there: '
      'all go along', () {
    final r = meet(
      snap([book('old', old)]),
      snap([book('new', longer, since: 3)]),
      snap([
        book(
          'old',
          old,
          at: 9,
          by: 'Bach',
          coda: 1,
          marks: {
            '1': [pen(.5)],
          },
          marked: 9,
        ),
      ]),
    );
    for (final s in [r.here, r.there]) {
      expect(fileOf(s), 'new');
      expect(codaOf(s), 2);
      expect(detailsOf(s)['composer'], 'Bach');
      expect(pagesOf(s), {
        '2': [pen(.5)],
      });
      expect(keptOf(s), isEmpty);
    }
    // For what only that device has of it.
    final put = r.plan.there.ops.whereType<PutScore>().single;
    expect(put.order, [null, 0, 1]);
  });

  test('a piece follows its page, with what it has', () {
    final r = meet(
      snap([book('old', old), piece(1)]),
      snap([book('new', longer, since: 3), piece(2, since: 3)]),
      snap([
        book('old', old),
        piece(
          1,
          marks: {
            '0': [pen(.4)],
          },
        ),
      ]),
    );
    for (final s in [r.here, r.there]) {
      expect(pageOfPiece(s), 2);
      expect(pagesOf(s, 'i'), {
        '0': [pen(.4)],
      });
    }
  });

  test('a piece made there while the pages changed here shows its music', () {
    final r = meet(
      snap([book('old', old)]),
      snap([book('new', longer, since: 3)]),
      snap([book('old', old), piece(0, since: 5)]),
    );
    expect([pageOfPiece(r.here), pageOfPiece(r.there)], [1, 1]);
  });

  test('what was on a page deleted there goes with it, new marks on a layer '
      'of their own', () {
    final base = snap([
      book(
        'old',
        old,
        coda: 1,
        marks: {
          '1': [pen(.1)],
        },
      ),
      piece(1),
    ]);
    Snapshot shorter() => Snapshot(
      scores: snap([
        book('new', ['p'], since: 5),
      ]).scores,
      goneScores: {'i': t(5)},
    );
    final gone = meet(base, shorter(), base);
    for (final s in [gone.here, gone.there]) {
      expect(s.scores.keys, ['a']);
      expect(codaOf(s), isNull);
      expect(inkOf(s), isNull);
    }
    final marked = meet(
      base,
      shorter(),
      snap([
        book(
          'old',
          old,
          coda: 1,
          marks: {
            '1': [pen(.1), pen(.6)],
          },
          marked: 9,
        ),
        piece(1),
      ]),
    );
    for (final s in [marked.here, marked.there]) {
      expect(keptOf(s), hasLength(1));
      expect(pagesOf(s).keys, ['0']);
    }
  });

  test('pages changed on both: the later, with what each put on pages it '
      'has', () {
    final base = snap([book('old', old)]);
    final r = meet(
      base,
      snap([
        book(
          'one',
          longer,
          since: 5,
          marks: {
            '1': [pen(.1)],
          },
          marked: 5,
        ),
      ]),
      snap([
        book(
          'two',
          ['q', 'p'],
          since: 7,
          marks: {
            '0': [pen(.2)],
          },
          marked: 7,
        ),
      ]),
    );
    for (final s in [r.here, r.there]) {
      expect(fileOf(s), 'two');
      expect(pagesOf(s), {
        '0': [pen(.2)],
        '1': [pen(.1)],
      });
    }
  });

  group('a page deleted here is back, as the PDF there is later:', () {
    Map<String, Object?> on(int page) => {
      'bookmarks': [
        {'title': 'Coda', 'start': page},
        {'title': 'Waltz', 'start': page, 'ownItem': true, 'item': 'i'},
      ],
      'notes': [
        {'text': 'Slower', 'page': page},
      ],
      'splits': {'$page': .4},
    };
    SideScore whole(
      String file,
      List<String> pages, {
      int since = 1,
      Map<String, Object?>? marks,
      Map<String, Object?>? drawn,
    }) => score(
      'a',
      title: 'Book',
      pdfHash: file,
      pages: pages.length,
      ids: pages,
      parts: {
        details: {'title': 'Book', 'marks': ?marks},
        ink: drawn,
      },
      times: {doc: since, details: since, ink: since},
    );
    final base = snap([
      whole(
        'old',
        old,
        marks: on(0),
        drawn: {
          '0': [pen(.1)],
          '1': [pen(.2)],
        },
      ),
      piece(
        0,
        marks: {
          '0': [pen(.3)],
        },
      ),
    ]);
    final shorter = Snapshot(
      scores: snap([
        whole(
          'less',
          ['q'],
          since: 5,
          drawn: {
            '0': [pen(.2)],
          },
        ),
      ]).scores,
      // It stays as it was in the Trash.
      trashed: {'i': base.scores['i']!},
      goneScores: {'i': t(5)},
    );
    Snapshot more(int since) => snap([
      whole(
        'more',
        longer,
        since: since,
        marks: on(1),
        drawn: {
          '1': [pen(.1)],
          '2': [pen(.2)],
        },
      ),
      piece(
        1,
        since: since,
        marks: {
          '0': [pen(.3)],
        },
      ),
    ]);

    void expectBack(Snapshot s) {
      expect(fileOf(s), 'more');
      expect(s.scores.keys, unorderedEquals(['a', 'i']));
      expect(pageOfPiece(s), 1);
      expect(pagesOf(s, 'i'), {
        '0': [pen(.3)],
      });
      final marks = detailsOf(s)['marks']! as Map;
      expect(marks['bookmarks'], hasLength(2));
      expect(((marks['notes'] as List).single as Map)['page'], 1);
      expect(marks['splits'], {'1': .4});
      expect(pagesOf(s), {
        '1': [pen(.1)],
        '2': [pen(.2)],
      });
      expect(keptOf(s), isEmpty);
    }

    test('with all that was on it', () {
      final r = meet(base, shorter, more(7));
      expectBack(r.here);
      expectBack(r.there);
    });

    test('with what was entered for its piece on both', () {
      SideScore entered(SideScore s, int day, Map<String, Object?> what) =>
          s.copyWith(
            sections: {
              ...s.sections,
              details: SectionValue(
                at: t(day),
                data: {...s.sections[details]!.data! as Map, ...what},
              ),
            },
          );
      final here = Snapshot(
        scores: shorter.scores,
        trashed: {
          'i': entered(base.scores['i']!, 4, {
            'tags': ['Recital'],
            'marks': {
              'notes': [
                {'text': 'By heart'},
                {'text': 'Softer', 'page': 0},
              ],
            },
          }),
        },
        goneScores: shorter.goneScores,
      );
      final there = more(7);
      there.scores['i'] = entered(there.scores['i']!, 7, {'rating': 4});
      final r = meet(base, here, there);
      for (final s in [r.here, r.there]) {
        expectBack(s);
        expect(detailsOf(s, 'i')['tags'], ['Recital']);
        expect(detailsOf(s, 'i')['rating'], 4);
        final notes = (detailsOf(s, 'i')['marks']! as Map)['notes'] as List;
        expect([for (final n in notes) (n as Map)['text']], ['By heart']);
      }
    });

    test('also through a folder', () {
      final all = both(base);
      final one = sync(edited(all.here, shorter), all.there, folder: true);
      final two = sync(edited(all.here, more(7)), one.there, folder: true);
      expectBack(two.here);
      expectBack(two.there);
      final back = sync(one.here, two.there, folder: true);
      expectBack(back.here);
      expectBack(back.there);
      expect(plan(back.here, back.there, folder: true).changes, 0);
    });

    test('but not when it was deleted later', () {
      final r = meet(base, shorter, more(3));
      for (final s in [r.here, r.there]) {
        expect(s.scores.keys, ['a']);
        expect(pagesOf(s), {
          '0': [pen(.2)],
        });
      }
    });
  });

  test('two PDFs that know nothing of each other: page by page', () {
    final r = sync(
      snap([
        score(
          'a',
          pdfHash: 'one',
          at: 5,
          parts: {
            ink: {
              '1': [pen(.1)],
            },
          },
        ),
      ]),
      snap([
        score(
          'a',
          pdfHash: 'two',
          parts: {
            ink: {
              '0': [pen(.2)],
            },
          },
        ),
      ]),
    );
    for (final s in [r.here, r.there]) {
      expect(fileOf(s), 'one');
      expect(marksOn(s, '1'), hasLength(1));
      expect(marksOn(s, '0'), hasLength(1));
    }
    expect(plan(r.here, r.there).changes, 0);
  });

  group('a side keeps its pages, with what is on them,', () {
    final base = both(
      snap([
        book(
          'old',
          old,
          coda: 1,
          marks: {
            '1': [pen(.1)],
          },
        ),
        piece(1),
      ]),
    ).here;
    final now = edited(
      base,
      snap(
        [
          book('new', ['p'], since: 3, at: 3, by: 'Bach'),
        ],
        gone: {'i': t(3)},
      ),
    );
    void expectOld(Synced r) {
      expect(fileOf(r.there), 'old');
      expect(codaOf(r.there), 1);
      expect(pagesOf(r.there).keys, ['1']);
      expect(r.plan.there.files, isEmpty);
    }

    test('when they are left out', () {
      expectOld(
        sync(
          now,
          base,
          leftOut: {(side: SyncSide.there, lane: Lane.details, uid: 'a')},
        ),
      );
    });

    test('when its markings are left out and would be lost', () {
      final by = [
        sync(now, base, options: const SyncOptions(annotations: false)),
        sync(
          now,
          base,
          leftOut: {(side: SyncSide.there, lane: Lane.annotations, uid: 'a')},
        ),
      ];
      for (final r in by) {
        expectOld(r);
        // What isn't about its pages still comes.
        expect(detailsOf(r.there)['composer'], 'Bach');
      }
      // Nothing would be: the pages come.
      final free = both(snap([book('old', old, coda: 1)])).here;
      final r = sync(
        edited(free, snap([book('new', longer, since: 3, coda: 2)])),
        free,
        options: const SyncOptions(annotations: false),
      );
      expect(fileOf(r.there), 'new');
      expect(codaOf(r.there), 2);
    });

    test('when a piece would go that may not be deleted', () {
      final r = sync(now, base, options: const SyncOptions(delete: false));
      expectOld(r);
      expect(pageOfPiece(r.there), 1);
    });
  });

  test('only missing its file, a score takes everything as before', () {
    final whole = snap([book('p', old, coda: 1, at: 5)]);
    final lacks = snap([book('p', old, coda: 0)]);
    lacks.scores['a']!.sections[doc] = SectionValue(
      at: t(1),
      data: {'pages': 2, 'ids': old, 'missing': pdf('p').toJson()},
    );
    final r = sync(lacks, whole);
    expect(fileOf(r.here), 'p');
    expect(codaOf(r.here), 1);
  });
}
