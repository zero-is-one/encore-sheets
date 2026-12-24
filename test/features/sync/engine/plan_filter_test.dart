import 'package:encore_sheets/core/models/score_section.dart';
import 'package:encore_sheets/features/sync/engine/plan_filter.dart';
import 'package:encore_sheets/features/sync/engine/planner.dart';
import 'package:encore_sheets/features/sync/engine/planner_options.dart';
import 'package:encore_sheets/features/sync/model/snapshot.dart';
import 'package:encore_sheets/features/sync/model/sync_event.dart';
import 'package:encore_sheets/features/sync/model/sync_options.dart';
import 'package:encore_sheets/features/sync/model/sync_plan.dart';
import 'package:flutter_test/flutter_test.dart';

DateTime t(int day) => DateTime.utc(2026, 12, day);

SideScore score(
  String uid, {
  int at = 1,
  Map<ScoreSection, Object?> parts = const {},
  String parent = '',
}) => SideScore(
  uid: uid,
  title: 'Piece $uid',
  parent: parent,
  sections: {
    ScoreSection.document: SectionValue(
      at: t(at),
      data: parent.isEmpty
          ? {'pages': 1, 'pdf': FileRef(hash: 'h$uid', size: 3).toJson()}
          : {
              'item': {'parent': parent, 'from': 0, 'to': 0},
            },
    ),
    for (final e in parts.entries)
      e.key: SectionValue(at: t(at), data: e.value),
  },
);

Snapshot snap(List<SideScore> s) =>
    Snapshot(scores: {for (final x in s) x.uid: x});

const twoWay = PlannerOptions(
  direction: SyncDirection.twoWay,
  rule: MergeRule.newest,
);

void main() {
  test('leaving a new score out drops it, its items and its file', () async {
    final plan = await Planner(
      snap([score('a'), score('b'), score('i', parent: 'a')]),
      snap([]),
      twoWay,
    ).run();
    expect(plan.there.changes, 3);
    final f = withoutLeftOut(plan, {
      (side: SyncSide.there, lane: Lane.newScores, uid: 'a'),
    });
    expect([for (final o in f.there.ops) (o as PutScore).score.uid], ['b']);
    expect(f.there.files.keys, ['hb']);
    expect(f.log.where((e) => e.uid == 'a'), isEmpty);
  });

  test('leaving one lane of a score out keeps its other parts', () async {
    final here = score(
      'a',
      at: 5,
      parts: {
        ScoreSection.details: {'rating': 5},
        ScoreSection.annotations: {
          '0': [
            {'k': 'pen', 'l': 0},
          ],
        },
      },
    );
    final there = score(
      'a',
      parts: {
        ScoreSection.details: {'rating': 1},
        ScoreSection.annotations: {
          '1': [
            {'k': 'pen', 'l': 0},
          ],
        },
      },
    );
    final plan = await Planner(snap([here]), snap([there]), twoWay).run();
    final f = withoutLeftOut(plan, {
      (side: SyncSide.there, lane: Lane.annotations, uid: 'a'),
    });
    expect((f.there.ops.single as PutScore).sections, {ScoreSection.details});
    expect(f.there.lanes[Lane.annotations], isEmpty);
    expect(plan.there.lanes[Lane.annotations], hasLength(1));
  });

  test(
    'a book stays when one of its pieces is left out of the Trash',
    () async {
      final plan = await Planner(
        Snapshot(goneScores: {'a': t(5), 'i': t(5), 'b': t(5)}),
        snap([score('a'), score('b'), score('i', parent: 'a')]),
        twoWay,
      ).run();
      expect(plan.there.changes, 3);
      final f = withoutLeftOut(plan, {
        (side: SyncSide.there, lane: Lane.trash, uid: 'i'),
      });
      expect([for (final o in f.there.ops) (o as TrashScore).uid], ['b']);
      expect(
        [
          for (final e in f.log)
            if (e.kind == SyncEventKind.trashing) e.uid,
        ],
        ['b'],
      );
    },
  );
}
