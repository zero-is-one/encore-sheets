import 'package:encore_sheets/core/models/score_section.dart';
import 'package:encore_sheets/features/reader/annotation/layers/annotation_layer.dart';
import 'package:encore_sheets/features/sync/engine/answers.dart';
import 'package:encore_sheets/features/sync/engine/merge_asker.dart';
import 'package:encore_sheets/features/sync/engine/plan_filter.dart';
import 'package:encore_sheets/features/sync/engine/planner.dart';
import 'package:encore_sheets/features/sync/engine/snapshot_ops.dart';
import 'package:encore_sheets/features/sync/model/ink_parts.dart';
import 'package:encore_sheets/features/sync/model/snapshot.dart';
import 'package:encore_sheets/features/sync/model/sync_event.dart';
import 'package:encore_sheets/features/sync/model/sync_options.dart';
import 'package:encore_sheets/features/sync/model/sync_plan.dart';
import 'package:flutter_test/flutter_test.dart';

import 'ink_fixtures.dart' show pen;
import 'planner_test.dart' show score, snap, t, twoWayNewest;

/// Bookmarks and markings go where the pages they were made on go.
const _doc = ScoreSection.document;
const _details = ScoreSection.details;
const _ink = ScoreSection.annotations;

/// Score "a" with PDF [file], changed on day [pages], and details from day
/// [edited]: composer [by], a bookmark on page [mark].
SideScore book(
  String file, {
  int pages = 1,
  String by = '',
  int mark = 0,
  int edited = 1,
  Map<String, Object?>? ink,
  int inked = 1,
}) => score(
  'a',
  title: 'Book',
  pdfHash: file,
  parts: {
    _details: {
      'composer': by,
      'marks': {
        'bookmarks': [
          {'title': 'Coda', 'page': mark},
        ],
      },
    },
    _ink: ink,
  },
  times: {_doc: pages, _details: edited, _ink: inked},
);

/// Piece "i" of it, on page [page] since day [at].
SideScore piece(int page, int at, {Map<String, Object?>? ink}) {
  final s = score('i', title: 'A piece', parent: 'a', parts: {_ink: ink});
  return s.copyWith(
    sections: {
      ...s.sections,
      _doc: SectionValue(
        at: t(at),
        data: {
          'pages': 1,
          'item': {'parent': 'a', 'from': page, 'to': page},
        },
      ),
    },
  );
}

/// The two sides after a sync that made all its changes.
Future<({Snapshot here, Snapshot there, SyncPlan plan})> merged(
  List<SideScore> here,
  List<SideScore> there, {
  SyncOptions options = twoWayNewest,
  MergeAsker? asker,
}) async {
  final (a, b) = (snap(here), snap(there));
  final p = await Planner(a.copy(), b.copy(), options, asker: asker).run();
  applyToSnapshot(a, p.here);
  applyToSnapshot(b, p.there);
  return (here: a, there: b, plan: p);
}

String fileOf(Snapshot s) => s.scores['a']!.pdf!.hash;
Map<Object?, Object?> detailsOf(Snapshot s) =>
    s.scores['a']!.sections[_details]!.data! as Map;
int markOn(Snapshot s) =>
    (((detailsOf(s)['marks']! as Map)['bookmarks'] as List).single
            as Map)['page']
        as int;
int pageOfPiece(Snapshot s) =>
    ((s.scores['i']!.sections[_doc]!.data! as Map)['item'] as Map)['from']
        as int;
Object? inkOf(Snapshot s, [String uid = 'a']) =>
    s.scores[uid]!.sections[_ink]!.data;

void main() {
  test('pages moved on one device, details edited later on another: both '
      'have both', () async {
    final r = await merged(
      [book('new', pages: 3, mark: 2, edited: 3)],
      [book('old', by: 'Bach', edited: 5)],
    );
    for (final s in [r.here, r.there]) {
      expect(fileOf(s), 'new');
      expect(markOn(s), 2);
      expect(detailsOf(s)['composer'], 'Bach');
    }
    final again = await Planner(r.here, r.there, twoWayNewest).run();
    expect(again.changes, 0);
  });

  test('a piece shows the pages its book moved it to', () async {
    final r = await merged(
      [book('new', pages: 3, mark: 2), piece(2, 3)],
      [book('old'), piece(0, 5)],
    );
    expect([pageOfPiece(r.here), pageOfPiece(r.there)], [2, 2]);
  });

  test('pages that can\'t go across keep what was made on them', () async {
    final here = [
      book(
        'old',
        by: 'Bach',
        edited: 5,
        ink: {
          '0': [pen(.1)],
        },
        inked: 9,
      ),
      piece(
        0,
        9,
        ink: {
          '0': [pen(.2)],
        },
      ),
    ];
    List<SideScore> there() => [book('new', pages: 3, mark: 2), piece(2, 3)];
    void expectKept(Snapshot s) {
      expect(fileOf(s), 'new');
      expect(markOn(s), 2);
      expect(inkOf(s), isNull);
      expect(inkOf(s, 'i'), isNull);
      expect(pageOfPiece(s), 2);
    }

    // One way, and the pages there are the newer.
    final oneWay = await merged(
      here,
      there(),
      options: const SyncOptions(
        direction: SyncDirection.toOther,
        rule: MergeRule.newest,
      ),
    );
    expectKept(oneWay.there);
    expect(detailsOf(oneWay.there)['composer'], 'Bach');

    // Asked whose pages, and left as they are.
    final skipped = await merged(
      here,
      there(),
      options: const SyncOptions(rule: MergeRule.ask),
      asker: AnsweringAsker(MergeAnswers(), _SkipsPages()),
    );
    expectKept(skipped.there);
    expect(fileOf(skipped.here), 'old');
    expect(detailsOf(skipped.there)['composer'], 'Bach');
  });

  test('markings made on another PDF go on a layer of their own, however '
      'alike the two are', () async {
    final r = await merged(
      [book('new', pages: 3), piece(0, 1)],
      [
        book(
          'old',
          ink: {
            '1': [pen(.3)],
          },
          inked: 9,
        ),
        piece(
          0,
          1,
          ink: {
            '0': [pen(.4)],
          },
        ),
      ],
    );
    for (final s in [r.here, r.there]) {
      for (final uid in ['a', 'i']) {
        final ink = inkOf(s, uid);
        final layer = inkLayersOf(ink).single;
        expect(AnnotationLayer.isKept(layer['id']! as int), isTrue);
        final mark = inkPagesOf(ink).values.single.single! as Map;
        expect(mark['l'], layer['id']);
      }
    }
    expect(r.plan.keptInk, {'a', 'i'});
  });

  test('new pages left out of the sync leave what was made on them '
      'behind', () async {
    SideScore audible(SideScore s, String name, int page) {
      final data = {
        'name': name,
        'ms': 9,
        'cues': [
          {'page': page, 'at': 5},
        ],
      };
      return s.copyWith(
        sections: {
          ...s.sections,
          ScoreSection.audio: SectionValue(at: t(page), data: data),
        },
      );
    }

    Future<Map<ScoreSection, SectionValue>> sent(String track) async {
      final here = snap([
        audible(
          book(
            'new',
            pages: 3,
            mark: 2,
            edited: 3,
            ink: {
              '2': [pen(.1)],
            },
            inked: 3,
          ),
          track,
          3,
        ),
        piece(2, 3),
      ]);
      final there = snap([audible(book('old'), 'Take 1', 1), piece(0, 1)]);
      final plan = withoutLeftOut(
        await Planner(here, there, twoWayNewest).run(),
        {(side: SyncSide.there, lane: Lane.details, uid: 'a')},
      );
      expect(plan.there.files, isEmpty);
      expect([
        for (final e in plan.log) e.lane,
      ], isNot(contains(Lane.annotations)));
      return {
        for (final o in plan.there.ops) ...(o as PutScore).score.sections,
      };
    }

    // The same audio: all that's new are its page turns.
    expect(await sent('Take 1'), isEmpty);
    // Other audio goes, without page turns for the other pages.
    final other = await sent('Take 2');
    expect(other.keys, [ScoreSection.audio]);
    expect(other[ScoreSection.audio]!.data, {'name': 'Take 2', 'ms': 9});
  });

  group('new pages stay out where markings on the old ones would be left '
      'behind', () {
    final moved = [
      book(
        'new',
        pages: 3,
        mark: 2,
        ink: {
          '2': [pen(.1)],
        },
      ),
      piece(2, 3),
    ];
    final marked = [
      book(
        'old',
        ink: {
          '0': [pen(.1)],
        },
      ),
      piece(0, 1),
    ];
    // Only a piece of it is marked, on another page of its two.
    final pieceMarked = [
      book('old'),
      piece(
        0,
        1,
        ink: {
          '0': [pen(.2)],
        },
      ),
    ];
    const noInk = SyncOptions(annotations: false);

    void expectOld(Snapshot s) {
      expect(fileOf(s), 'old');
      expect(markOn(s), 0);
      expect(pageOfPiece(s), 0);
    }

    test('with annotations left out', () async {
      expectOld((await merged(moved, marked, options: noInk)).there);
      expectOld((await merged(moved, pieceMarked, options: noInk)).there);
      final free = [book('old'), piece(0, 1)];
      final r = await merged(moved, free, options: noInk);
      expect(fileOf(r.there), 'new');
      expect(pageOfPiece(r.there), 2);
      expect(inkOf(r.there), isNull);
    });

    test('on a piece the other side never got', () async {
      final there = [book('old'), pieceMarked.last];
      final alone = [moved.first];
      expectOld((await merged(alone, there, options: noInk)).there);
      // It can't be told which of the new pages it's on.
      for (final r in [
        await merged(alone, there),
        await merged(alone, [book('old'), piece(0, 1)]),
      ]) {
        expectOld(r.there);
        expect(fileOf(r.here), 'new');
        expect(r.here.scores.keys, ['a']);
        expect(r.plan.keptInk, isEmpty);
        expect(r.plan.changes, 0);
      }
    });

    test('unless it goes to the Trash, deleted with its page', () async {
      final here = snap([book('new', pages: 3, mark: 2)], gone: {'i': t(3)});
      final edited = piece(
        0,
        9,
        ink: {
          '0': [pen(.2)],
        },
      );
      final there = snap([book('old'), edited]);
      final p = await Planner(here.copy(), there.copy(), twoWayNewest).run();
      expect(p.here.ops, isEmpty);
      final trashed = p.there.ops.whereType<TrashScore>().single;
      expect(trashed.uid, 'i');
      expect(trashed.at.isAfter(t(9)), isTrue);
      applyToSnapshot(there, p.there);
      expect(fileOf(there), 'new');

      // Kept after all: with the pages it's on.
      final kept = withoutLeftOut(p, {
        (side: SyncSide.there, lane: Lane.trash, uid: 'i'),
      });
      expect(kept.changes, 0);

      // Another piece holds the book: this one stays too.
      final two = snap([
        book('old'),
        edited,
        score('i2', title: 'Another', parent: 'a'),
      ]);
      final held = await Planner(here, two, twoWayNewest).run();
      expect(held.changes, 0);
    });

    test('with bookmarks left out', () async {
      const options = SyncOptions(details: false);
      expectOld((await merged(moved, marked, options: options)).there);
    });

    test('with only the PDF taken when asked', () async {
      for (final there in [marked, pieceMarked]) {
        final r = await merged(
          moved,
          there,
          options: const SyncOptions(rule: MergeRule.ask),
          asker: _OnlyPages(),
        );
        expectOld(r.there);
        expect(r.plan.changes, 0);
        expect(
          r.plan.log.where((e) => e.kind == SyncEventKind.updating),
          isEmpty,
        );
      }
    });

    test('with its markings unticked', () async {
      final plan = await Planner(snap(moved), snap(marked), twoWayNewest).run();
      expect(plan.there.changes, 2);
      final left = withoutLeftOut(plan, {
        (side: SyncSide.there, lane: Lane.annotations, uid: 'a'),
      });
      expect(left.there.changes, 0);
      expect(left.there.files, isEmpty);
    });
  });

  test('a piece deleted with its page stays when the new pages are left '
      'out', () async {
    final plan = await Planner(
      snap([book('new', pages: 3)], gone: {'i': t(3)}),
      snap([book('old'), piece(0, 9)]),
      twoWayNewest,
    ).run();
    expect(plan.there.ops.whereType<TrashScore>().single.uid, 'i');
    final left = withoutLeftOut(plan, {
      (side: SyncSide.there, lane: Lane.details, uid: 'a'),
    });
    expect(left.there.ops, isEmpty);
  });

  test('a track left out is noted: its page turns are for the old '
      'pages', () async {
    SideScore side(String file, int day) {
      final b = book(file, pages: day);
      return b.copyWith(
        sections: {
          ...b.sections,
          ScoreSection.audio: SectionValue(
            at: t(day),
            data: {'name': 'Track', 'ms': day},
          ),
        },
      );
    }

    final plan = await Planner(
      snap([side('new', 3)]),
      snap([side('old', 1)]),
      twoWayNewest,
    ).run();
    expect(plan.there.oldTurns, isEmpty);
    final left = withoutLeftOut(plan, {
      (side: SyncSide.there, lane: Lane.audio, uid: 'a'),
    });
    expect(left.there.oldTurns, {'a'});
    expect(SidePlan.fromJson(left.there.toJson()).oldTurns, {'a'});
  });

  test('a new piece waits for the pages it was made on', () async {
    SideScore other() => score('i2', title: 'Another', parent: 'a');
    final moved = [
      book('new', pages: 3, mark: 2),
      score(
        'i2',
        title: 'Another',
        parent: 'a',
        parts: {
          _ink: {
            '0': [pen(.1)],
          },
        },
      ),
    ];
    final marked = [
      book(
        'old',
        ink: {
          '0': [pen(.1)],
        },
      ),
    ];
    const noInk = SyncOptions(annotations: false);
    bool adds(SyncPlan p) => p.log.any((e) => e.kind == SyncEventKind.adding);

    final held = await merged(moved, marked, options: noInk);
    expect(fileOf(held.there), 'old');
    expect(held.there.scores.keys, ['a']);
    expect(adds(held.plan), isFalse);

    // The pages unticked.
    final plan = await Planner(snap(moved), snap(marked), twoWayNewest).run();
    expect(adds(plan), isTrue);
    final left = withoutLeftOut(plan, {
      (side: SyncSide.there, lane: Lane.details, uid: 'a'),
    });
    expect(left.there.ops, isEmpty);
    expect(adds(left), isFalse);

    // With them, or on pages both have, it comes along.
    final all = await merged(moved, marked);
    expect(all.there.scores.keys, ['a', 'i2']);
    final alike = await merged([book('old'), other()], marked, options: noInk);
    expect(alike.there.scores.keys, ['a', 'i2']);
    expect(adds(alike.plan), isTrue);
  });

  test('a book that waits for a piece only one side has says so', () async {
    List<String> said(SyncPlan p) => [
      for (final e in p.log)
        if (e.kind == SyncEventKind.heldBook)
          '${e.name}, ${e.side!.name}: ${e.pieces}',
    ];
    List<SideScore> pieces(int count) => [
      for (var i = 0; i < count; i++)
        score('p$i', title: 'Piece $i', parent: 'a'),
    ];
    final p = await Planner(
      snap([book('new', pages: 3)]),
      snap([book('old'), ...pieces(1)]),
      twoWayNewest,
    ).run();
    expect(p.changes, 0);
    expect(said(p), ['Book, there: Piece 0']);
    // Something else is left out.
    final less = withoutLeftOut(p, {
      (side: SyncSide.here, lane: Lane.midi, uid: 'x'),
    });
    expect(said(less), said(p));
    final many = await Planner(
      snap([book('old'), ...pieces(4)]),
      snap([book('new', pages: 3)]),
      twoWayNewest,
    ).run();
    expect(said(many), ['Book, here: Piece 0, Piece 1, Piece 2, …']);
    // It goes on once they're gone.
    final gone = await merged([book('new', pages: 3)], [book('old')]);
    expect(said(gone.plan), isEmpty);
    expect(fileOf(gone.there), 'new');
  });

  test('adding only what is new, a new piece waits until its book is the '
      'same', () async {
    const onlyNew = SyncOptions(rule: MergeRule.onlyNew);
    final other = score('b', title: 'Another');
    final mine = [book('new', pages: 3), piece(1, 3), other];
    final r = await merged(mine, [book('old')], options: onlyNew);
    expect(r.there.scores.keys, unorderedEquals(['a', 'b']));
    expect(r.plan.log.where((e) => e.uid == 'i'), isEmpty);
    final same = await merged(mine, [book('new', pages: 1)], options: onlyNew);
    expect(same.there.scores.keys, contains('i'));
  });

  test('only missing its file, a score takes everything as before', () async {
    final whole = book('p', mark: 1, edited: 5);
    final lacks = book('p', mark: 0);
    lacks.sections[_doc] = SectionValue(at: t(1), data: {'pages': 2});
    final r = await merged([lacks], [whole]);
    expect(fileOf(r.here), 'p');
    expect(markOn(r.here), 1);
  });
}

/// This device's pages, and nothing else.
class _OnlyPages extends _SkipsPages {
  @override
  Future<MergeAnswer> ask(MergeQuestion q) async =>
      (pick: q.section == _doc ? SyncSide.here : null, forAll: false);
}

/// Skips the question about the pages; this device's everything else.
class _SkipsPages implements MergeAsker {
  @override
  Future<MergeAnswer> ask(MergeQuestion q) async =>
      (pick: q.section == _doc ? null : SyncSide.here, forAll: false);

  @override
  Future<String?> whichScore(
    SideScore score,
    SyncSide side,
    List<SideScore> candidates,
  ) async => null;
}
