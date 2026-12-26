import 'dart:collection';

import 'package:encore_sheets/core/models/score_section.dart';
import 'package:encore_sheets/features/sync/engine/planner.dart';
import 'package:encore_sheets/features/sync/model/snapshot.dart';
import 'package:encore_sheets/features/sync/model/sync_event.dart';
import 'package:encore_sheets/features/sync/model/sync_options.dart';
import 'package:encore_sheets/features/sync/model/sync_plan.dart';
import 'package:flutter_test/flutter_test.dart';

import 'sides.dart';

/// Counts how often it's gone through as a whole.
class _Counted extends MapBase<String, SideScore> {
  _Counted(this._of);

  final Map<String, SideScore> _of;
  int rounds = 0;

  @override
  Iterable<String> get keys {
    rounds++;
    return _of.keys;
  }

  @override
  bool containsKey(Object? key) => _of.containsKey(key);
  @override
  SideScore? operator [](Object? key) => _of[key];
  @override
  void operator []=(String key, SideScore value) => _of[key] = value;
  @override
  SideScore? remove(Object? key) => _of.remove(key);
  @override
  void clear() => _of.clear();
}

void main() {
  group('rules between options', () {
    test('a backup only updates this device, without folder options', () {
      final o = SyncRules.effective(
        SyncRules.defaults(SyncMode.backup)
            .copyWith(searchNew: true, checkChanged: true),
        SyncMode.backup,
      );
      expect(o.direction, SyncDirection.toThis);
      expect(o.searchNew || o.checkChanged, isFalse);
    });

    test('search for new files is two-way only', () {
      final o = SyncRules.effective(
        const SyncOptions(direction: SyncDirection.toOther, searchNew: true),
        SyncMode.cloud,
      );
      expect(o.searchNew, isFalse);
    });
  });

  group('a score both sides have', () {
    SideScore rated(int n, int day) => score(
      'a',
      parts: {
        ScoreSection.details: {'title': 'Piece', 'rating': n},
      },
      times: {ScoreSection.details: day},
    );

    test('the newest wins, two-way', () {
      final p = plan(snap([rated(1, 1)]), snap([rated(5, 3)]));
      final put = p.here.ops.single as PutScore;
      expect(put.sections, {ScoreSection.details});
      expect(p.there.ops, isEmpty);
      expect(p.byClock, hasLength(1));
    });

    test('one way, the other side is made to match', () {
      final p = plan(
        snap([rated(1, 1)]),
        snap([rated(5, 3)]),
        options: const SyncOptions(direction: SyncDirection.toOther),
      );
      expect(p.here.ops, isEmpty);
      final put = p.there.ops.single as PutScore;
      expect(
        (put.score.sections[ScoreSection.details]!.data! as Map)['rating'],
        1,
      );
    });

    test('edits to different parts on each side are both kept', () {
      final here = score(
        'a',
        parts: {
          ScoreSection.annotations: {
            '0': [pen(.1)],
          },
        },
        times: {ScoreSection.annotations: 5},
      );
      final p = plan(snap([here]), snap([rated(4, 5)]));
      expect((p.here.ops.single as PutScore).sections, {ScoreSection.details});
      expect((p.there.ops.single as PutScore).sections, {
        ScoreSection.annotations,
      });
    });

    test('one lane of it left out: the others still go', () {
      final here = snap([
        score(
          'a',
          at: 5,
          parts: {
            ScoreSection.details: {'rating': 5},
            ScoreSection.annotations: {
              '0': [pen(.1)],
            },
          },
        ),
      ]);
      final there = snap([rated(1, 1)]);
      expect(plan(here, there).there.lanes[Lane.annotations], hasLength(1));
      final p = plan(
        here,
        there,
        leftOut: {(side: SyncSide.there, lane: Lane.annotations, uid: 'a')},
      );
      expect((p.there.ops.single as PutScore).sections, {ScoreSection.details});
      expect(p.there.lanes[Lane.annotations], isEmpty);
    });
  });

  group('a score one side has', () {
    final s = score('a', title: 'Ave Maria', pdfHash: 'x');

    test('two-way adds it, with its PDF', () {
      final p = plan(snap([s]), snap([]));
      expect((p.there.ops.single as PutScore).isNew, isTrue);
      expect(p.there.files.keys, ['x']);
      expect(p.there.lanes[Lane.newScores]!.map((i) => i.title), ['Ave Maria']);
    });

    test('a newer deletion there sends it to the Trash here', () {
      final p = plan(snap([s]), snap([], gone: {'a': t(9)}));
      expect(p.here.ops.single, isA<TrashScore>());
    });

    test('an edit after the deletion brings it back, for good', () {
      final r = sync(snap([score('a', at: 10)]), snap([], gone: {'a': t(9)}));
      expect((r.plan.there.ops.single as PutScore).isNew, isTrue);
      expect(r.plan.byClock, hasLength(1));
      // A third device, still without it, has it come back too.
      final third = sync(snap([], gone: {'a': t(9)}), r.there);
      expect(third.here.scores.keys, ['a']);
    });

    test('unchanged since the last sync it stays deleted, whatever the clocks '
        'say', () {
      final old = both(snap([score('a', at: 9)])).here;
      final gone = edited(old, snap([], gone: {'a': t(2)}));
      final p = plan(old, gone);
      final op = p.here.ops.single as TrashScore;
      expect(op.at.isAfter(t(9)), isTrue);
      expect(p.byClock, isEmpty);
    });

    test('deleting off keeps it', () {
      final p = plan(
        snap([s]),
        snap([], gone: {'a': t(9)}),
        options: const SyncOptions(delete: false),
      );
      expect(p.changes, 0);
    });

    test('one-way to this side deletes what the source lacks', () {
      final p = plan(
        snap([s]),
        snap([]),
        options: const SyncOptions(direction: SyncDirection.toThis),
      );
      expect(p.here.ops.single, isA<TrashScore>());
    });

    test('an item brings its book along, before it', () {
      final book = score('p', title: 'Real Book', pdfHash: 'book');
      final item = score('i', title: 'Autumn Leaves', parent: 'p');
      final p = plan(snap([item, book]), snap([]));
      expect(p.there.ops, hasLength(2));
    });

    test('a book its pieces still use is never deleted', () {
      final book = score('p', title: 'Real Book');
      final item = score('i', parent: 'p', at: 10);
      final p = plan(snap([book, item]), snap([], gone: {'p': t(9)}));
      expect(p.here.ops.whereType<TrashScore>(), isEmpty);
      expect(p.there.ops.whereType<PutScore>(), hasLength(2));
      expect(p.log.map((e) => e.kind), contains(SyncEventKind.keptParent));
    });

    test('a piece made where nobody heard its book was deleted comes back '
        'with it', () {
      final book = score('p', title: 'Real Book', at: 10);
      final item = score('i', parent: 'p', at: 8);
      final gone = snap([], gone: {'p': t(9)});
      final p = plan(snap([book, item]), gone);
      expect(p.here.ops, isEmpty);
      expect(p.there.ops.whereType<PutScore>(), hasLength(2));
      // It goes with it, too.
      final old = snap([score('p', title: 'Real Book'), item]);
      expect(plan(old, gone).here.ops.whereType<TrashScore>(), hasLength(2));
    });

    test('a book marked where nobody heard it was deleted comes back with '
        'the pieces deleted along, not with one deleted before', () {
      final all = [
        score('p', title: 'Real Book'),
        for (final uid in ['i', 'j']) score(uid, parent: 'p'),
      ];
      final base = both(snap(all)).here;
      final gone = edited(
        base,
        snap([], gone: {'p': t(9), 'i': t(9), 'j': t(8)}),
      );
      final marked = edited(
        base,
        snap([
          score(
            'p',
            title: 'Real Book',
            parts: {
              ScoreSection.annotations: {
                '0': [pen(.1)],
              },
            },
            times: {ScoreSection.annotations: 10},
          ),
          ...all.skip(1),
        ]),
      );
      final r = sync(gone, marked);
      for (final s in [r.here, r.there]) {
        expect(s.scores.keys, unorderedEquals(['p', 'i']));
      }
      expect(plan(r.here, r.there).changes, 0);
    });

    test('without its PDF it goes to a folder, but to no device', () {
      final lacks = score('p', title: 'Real Book');
      final here = snap([
        lacks.copyWith(
          sections: {
            ...lacks.sections,
            ScoreSection.document: SectionValue(
              at: t(1),
              data: {'pages': 2, 'missing': pdf('p').toJson()},
            ),
          },
        ),
        score('i', parent: 'p'),
      ]);
      final r = sync(here, snap([]), folder: true);
      expect(r.there.scores, hasLength(2));
      for (final p in [
        plan(snap([]), r.there, folder: true),
        plan(snap([]), here),
      ]) {
        expect(p.changes, 0);
        expect(
          [
            for (final e in p.log)
              if (e.kind == SyncEventKind.noPdf) e.name,
          ],
          ['Real Book'],
        );
      }
      expect(plan(here, snap([])).changes, 0);
      // Once somebody has it.
      final whole = sync(
        snap([lacks, score('i', parent: 'p')]),
        r.there,
        folder: true,
      );
      expect(plan(snap([]), whole.there, folder: true).here.changes, 2);
    });

    test('that it came back goes on through a side that never lost it', () {
      final recovered = Snapshot(
        scores: {
          'a': s.copyWith(
            sections: {
              ...s.sections,
              ScoreSection.display: SectionValue(at: t(12), data: null),
            },
          ),
        },
      );
      final r = sync(recovered, snap([s]));
      expect(r.plan.there.changes, 1);
      expect(plan(r.here, r.there).changes, 0);
      final third = plan(snap([], gone: {'a': t(9)}), r.there);
      expect((third.here.ops.single as PutScore).isNew, isTrue);
    });

    test('left out, its pieces and file stay out too', () {
      final p = plan(
        snap([
          score('a', pdfHash: 'x'),
          score('b', pdfHash: 'y'),
          score('i', parent: 'a'),
        ]),
        snap([]),
        leftOut: {(side: SyncSide.there, lane: Lane.newScores, uid: 'a')},
      );
      expect([for (final o in p.there.ops) (o as PutScore).score.uid], ['b']);
      expect(p.there.files.keys, ['y']);
      expect(p.log.where((e) => e.uid == 'a'), isEmpty);
    });

    test('a book stays when one of its pieces is left out of the Trash', () {
      final here = snap([], gone: {'a': t(5), 'i': t(5), 'b': t(5)});
      final there = snap([
        score('a', pdfHash: 'x'),
        score('b', pdfHash: 'y'),
        score('i', parent: 'a'),
      ]);
      expect(plan(here, there).there.changes, 3);
      final p = plan(
        here,
        there,
        leftOut: {(side: SyncSide.there, lane: Lane.trash, uid: 'i')},
      );
      expect([for (final o in p.there.ops) (o as TrashScore).uid], ['b']);
    });
  });

  group('matching', () {
    test('the same PDF under different uids is one score', () {
      final p = plan(
        snap([score('aaa', pdfHash: 'same')]),
        snap([score('bbb', pdfHash: 'same')]),
      );
      expect(p.there.ops.whereType<ReUid>().single.to, 'aaa');
      expect(p.there.ops.whereType<PutScore>(), isEmpty);
    });

    test('an item goes on with the uid its score gets', () {
      final item = score('i', parent: 'bbb');
      final p = plan(
        snap([score('aaa', pdfHash: 'same')]),
        snap([score('bbb', pdfHash: 'same'), item]),
      );
      final sent = (p.here.ops.single as PutScore).score;
      expect(sent.parent, 'aaa');
      final doc = sent.sections[ScoreSection.document]!;
      expect(((doc.data! as Map)['item'] as Map)['parent'], 'aaa');
      expect(doc.at, item.sections[ScoreSection.document]!.at);
    });

    test('of several, the one with its title', () {
      List<String> paired(String title) {
        final p = plan(
          snap([score('aaa', title: title, pdfHash: 'same')]),
          snap([
            score('b1', title: 'One', pdfHash: 'same'),
            score('b2', title: 'Two', pdfHash: 'same'),
          ]),
        );
        return [for (final r in p.there.ops.whereType<ReUid>()) r.from];
      }

      expect(paired('Two'), ['b2']);
      expect(paired('Three'), isEmpty);
    });

    test('one with another title leaves it to the one with its title', () {
      final p = plan(
        snap([
          score('a1', title: 'One', pdfHash: 'same'),
          score('a2', title: 'Two', pdfHash: 'same'),
        ]),
        snap([score('b2', title: 'Two', pdfHash: 'same')]),
      );
      expect(p.there.ops.whereType<ReUid>().single.to, 'a2');
      expect(p.there.ops.whereType<PutScore>().single.score.title, 'One');
      expect(p.here.changes, 0);
    });
  });

  group('tracks', () {
    SideScore piece(Object? track, int at) => score(
      'a',
      parts: {ScoreSection.audio: track},
      times: {ScoreSection.audio: at},
    );
    final track = {
      'name': 'Take',
      'ms': 9,
      'file': const FileRef(hash: 'h', size: 1).toJson(),
    };

    test('left out by the options, none is sent or taken off', () {
      for (final (a, b) in [(1, 9), (9, 1)]) {
        final p = plan(
          snap([piece(null, a)]),
          snap([piece(track, b)]),
          options: const SyncOptions(audio: false),
        );
        expect(p.changes, 0);
      }
    });

    test('one a folder has no file of goes to no device without it', () {
      final folder = snap([
        piece({'name': 'Take', 'ms': 9, 'missing': track['file']}, 5),
      ]);
      expect(plan(snap([piece(null, 1)]), folder, folder: true).changes, 0);
      // The device that has it sends it again.
      final r = sync(snap([piece(track, 1)]), folder, folder: true);
      expect(r.there.scores['a']!.audio?.hash, 'h');
      expect(r.plan.here.ops, isEmpty);
    });

    test('made to match a side that lost its recording, another one stays as '
        'it is', () {
      Map<String, Object?> take(String file, String key, int turn) => {
        'name': 'Take $file',
        'ms': turn,
        key: FileRef(hash: file, size: 1).toJson(),
        'cues': [
          {'page': 2, 'at': turn, 'of': file},
        ],
      };
      final r = sync(
        snap([piece(take('x', 'file', 5), 1)]),
        snap([piece(take('y', 'missing', 7), 9)]),
        options: const SyncOptions(direction: SyncDirection.toThis),
        folder: true,
      );
      expect(r.plan.here.ops, isEmpty);
      expect(r.here.scores['a']!.audio?.hash, 'x');
    });
  });

  test('a larger library is not gone through more often', () {
    int rounds(int n) {
      final scores = _Counted({for (var i = 0; i < n; i++) '$i': score('$i')});
      Planner(Snapshot(scores: scores), Snapshot(), const SyncOptions()).run();
      return scores.rounds;
    }

    expect(rounds(40), rounds(4));
  });

  test('a lost recording gives nothing to another of its name and length', () {
    Map<String, Object?> take(String file, String key, int turn) => {
      'name': 'Take 1',
      'ms': 9,
      'volume': turn / 10,
      key: FileRef(hash: file, size: 1).toJson(),
      'cues': [
        {'page': 2, 'at': turn, 'of': file},
      ],
    };
    SideScore piece(Map<String, Object?> data, int at) => score(
      'a',
      times: {ScoreSection.audio: at},
      parts: {ScoreSection.audio: data},
    );
    final r = sync(
      snap([piece(take('x', 'file', 5), 1)]),
      snap([piece(take('y', 'missing', 7), 9)]),
      folder: true,
    );
    for (final side in [r.here, r.there]) {
      final data = side.scores['a']!.sections[ScoreSection.audio]!.data! as Map;
      expect(FileRef.inData(data, 'file')?.hash, 'x');
      expect(data['volume'], 0.5);
      expect(((data['cues'] as List).single as Map)['at'], 5);
    }
  });

  test('a plan survives the wire', () {
    final p = plan(snap([score('a')]), snap([]));
    final back = SidePlan.fromJson(p.there.toJson());
    expect((back.ops.single as PutScore).score.uid, 'a');
    expect(back.files.keys, ['p']);
    expect(back.records.keys, ['score/a']);
  });
}
