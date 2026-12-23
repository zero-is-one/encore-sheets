import 'package:encore_sheets/core/models/score_section.dart';
import 'package:encore_sheets/features/sync/engine/merge_asker.dart';
import 'package:encore_sheets/features/sync/engine/planner.dart';
import 'package:encore_sheets/features/sync/model/snapshot.dart';
import 'package:encore_sheets/features/sync/model/sync_options.dart';
import 'package:encore_sheets/features/sync/model/sync_plan.dart';
import 'package:flutter_test/flutter_test.dart';

DateTime t(int day) => DateTime.utc(2026, 12, day);

FileRef pdf(String h) => FileRef(hash: h, size: h.length);

SideScore score(
  String uid, {
  String title = 'Piece',
  int at = 1,
  String pdfHash = 'p',
  Map<ScoreSection, Object?> parts = const {},
  Map<ScoreSection, int> times = const {},
  String parent = '',
}) => SideScore(
  uid: uid,
  title: title,
  parent: parent,
  sections: {
    ScoreSection.document: SectionValue(
      at: t(times[ScoreSection.document] ?? at),
      data: parent.isEmpty
          ? {'pages': 2, 'pdf': pdf(pdfHash).toJson()}
          : {
              'pages': 1,
              'item': {'parent': parent, 'from': 0, 'to': 0},
            },
    ),
    for (final s in ScoreSection.values)
      if (s != ScoreSection.document)
        s: SectionValue(at: t(times[s] ?? at), data: parts[s]),
  },
);

Snapshot snap(List<SideScore> scores, {Map<String, DateTime>? gone}) =>
    Snapshot(scores: {for (final s in scores) s.uid: s}, goneScores: gone);

Future<SyncPlan> plan(
  Snapshot here,
  Snapshot there,
  SyncOptions o, {
  MergeAsker? asker,
}) => Planner(here, there, o, asker: asker).run();

const twoWayNewest = SyncOptions(
  direction: SyncDirection.twoWay,
  rule: MergeRule.newest,
);

class _Asker implements MergeAsker {
  _Asker(this.answers);

  final List<MergeAnswer> answers;
  final asked = <MergeQuestion>[];

  @override
  Future<MergeAnswer> ask(MergeQuestion q) async {
    asked.add(q);
    return answers.removeAt(0);
  }

  @override
  Future<String?> whichScore(
    SideScore score,
    SyncSide side,
    List<SideScore> candidates,
  ) async => candidates.last.uid;
}

void main() {
  group('rules between options', () {
    test('direction turns the merge rule to fit', () {
      const o = SyncOptions(
        rule: MergeRule.newest,
        direction: SyncDirection.twoWay,
      );
      expect(
        SyncRules.withDirection(o, SyncDirection.toOther).rule,
        MergeRule.alwaysThis,
      );
      expect(
        SyncRules.withDirection(o, SyncDirection.toThis).rule,
        MergeRule.alwaysOther,
      );
      expect(
        SyncRules.withDirection(
          o.copyWith(rule: MergeRule.alwaysThis),
          SyncDirection.toThis,
        ).rule,
        MergeRule.alwaysOther,
      );
      expect(
        SyncRules.withDirection(
          o.copyWith(rule: MergeRule.alwaysOther),
          SyncDirection.twoWay,
        ).rule,
        MergeRule.newest,
      );
    });

    test('asking rules hide add and delete; only-new forbids deleting', () {
      const ask = SyncOptions(rule: MergeRule.ask);
      expect(SyncRules.showsAddDelete(ask), isFalse);
      expect(SyncRules.adds(ask), isTrue);
      expect(
        SyncRules.deletes(const SyncOptions(rule: MergeRule.onlyNew)),
        isFalse,
      );
    });

    test('a backup always updates this device, without folder options', () {
      final o = SyncRules.effective(
        const SyncOptions(searchNew: true, checkChanged: true),
        SyncMode.backup,
      );
      expect(o.direction, SyncDirection.toThis);
      expect(o.searchNew || o.checkChanged, isFalse);
    });

    test('search for new files is two-way only', () {
      final o = SyncRules.effective(
        const SyncOptions(
          direction: SyncDirection.toOther,
          rule: MergeRule.alwaysThis,
          searchNew: true,
        ),
        SyncMode.cloud,
      );
      expect(o.searchNew, isFalse);
    });
  });

  group('a part both sides have', () {
    final older = score(
      'a',
      parts: {
        ScoreSection.details: {'rating': 1},
      },
    );
    final newer = score(
      'a',
      parts: {
        ScoreSection.details: {'rating': 5},
      },
      times: {ScoreSection.details: 3},
    );

    test('newest wins, two-way', () async {
      final p = await plan(snap([older]), snap([newer]), twoWayNewest);
      final put = p.here.ops.single as PutScore;
      expect(put.sections, {ScoreSection.details});
      expect(p.there.ops, isEmpty);
    });

    test('one-way never changes the protected side', () async {
      // The other side is newer, but only the other side may change.
      final p = await plan(
        snap([older]),
        snap([newer]),
        const SyncOptions(
          direction: SyncDirection.toOther,
          rule: MergeRule.newest,
        ),
      );
      expect(p.here.ops, isEmpty);
      expect(p.there.ops, isEmpty);
    });

    test('always this side, one-way to the other', () async {
      final p = await plan(
        snap([older]),
        snap([newer]),
        const SyncOptions(
          direction: SyncDirection.toOther,
          rule: MergeRule.alwaysThis,
        ),
      );
      expect((p.there.ops.single as PutScore).score.sections.keys, [
        ScoreSection.details,
      ]);
    });

    test('only add new leaves it alone', () async {
      final p = await plan(
        snap([older]),
        snap([newer]),
        const SyncOptions(
          direction: SyncDirection.twoWay,
          rule: MergeRule.onlyNew,
        ),
      );
      expect(p.changes, 0);
    });

    test('a part switched off is not compared', () async {
      final p = await plan(
        snap([older]),
        snap([newer]),
        twoWayNewest.copyWith(details: false),
      );
      expect(p.changes, 0);
    });

    test('edits to different parts on each side are both kept', () async {
      final here = score(
        'a',
        parts: {
          ScoreSection.annotations: {
            '0': [
              {'k': 'pen', 'l': 0},
            ],
          },
        },
        times: {ScoreSection.annotations: 5},
      );
      final there = score(
        'a',
        parts: {
          ScoreSection.details: {'rating': 4},
        },
        times: {ScoreSection.details: 5},
      );
      final p = await plan(snap([here]), snap([there]), twoWayNewest);
      expect((p.here.ops.single as PutScore).sections, {ScoreSection.details});
      expect((p.there.ops.single as PutScore).sections, {
        ScoreSection.annotations,
      });
    });

    test('ask: the answer decides, and can answer the rest', () async {
      final a = score(
        'a',
        parts: {
          ScoreSection.details: {'rating': 1},
          ScoreSection.midi: {'messages': <Object?>[]},
        },
      );
      final b = score(
        'a',
        parts: {
          ScoreSection.details: {'rating': 2},
          ScoreSection.midi: {
            'messages': [1],
          },
        },
      );
      final asker = _Asker([(pick: SyncSide.there, forAll: true)]);
      final p = await plan(
        snap([a]),
        snap([b]),
        const SyncOptions(direction: SyncDirection.twoWay, rule: MergeRule.ask),
        asker: asker,
      );
      expect(asker.asked, hasLength(1));
      expect((p.here.ops.single as PutScore).sections, {
        ScoreSection.details,
        ScoreSection.midi,
      });
    });

    test('a preview counts questions instead of asking', () async {
      final p = await plan(
        snap([older]),
        snap([newer]),
        const SyncOptions(direction: SyncDirection.twoWay, rule: MergeRule.ask),
      );
      expect(p.unanswered, 1);
      expect(p.changes, 0);
    });
  });

  group('a score one side has', () {
    final s = score('a', title: 'Ave Maria', pdfHash: 'x');

    test('two-way adds it, with its PDF', () async {
      final p = await plan(snap([s]), snap([]), twoWayNewest);
      final put = p.there.ops.single as PutScore;
      expect(put.isNew, isTrue);
      expect(p.there.files.keys, ['x']);
      expect(p.there.lanes[Lane.newScores]!.map((i) => i.title), ['Ave Maria']);
    });

    test('a newer deletion there sends it to the Trash here', () async {
      final p = await plan(
        snap([s]),
        snap([], gone: {'a': t(9)}),
        twoWayNewest,
      );
      expect(p.here.ops.single, isA<TrashScore>());
    });

    test('an edit after the deletion brings it back', () async {
      final p = await plan(
        snap([score('a', at: 10)]),
        snap([], gone: {'a': t(9)}),
        twoWayNewest,
      );
      expect((p.there.ops.single as PutScore).isNew, isTrue);
    });

    test('deleting off keeps it', () async {
      final p = await plan(
        snap([s]),
        snap([], gone: {'a': t(9)}),
        twoWayNewest.copyWith(delete: false),
      );
      expect(p.changes, 0);
    });

    test('one-way to this side deletes what the source lacks', () async {
      final p = await plan(
        snap([s]),
        snap([]),
        const SyncOptions(
          direction: SyncDirection.toThis,
          rule: MergeRule.alwaysOther,
        ),
      );
      expect(p.here.ops.single, isA<TrashScore>());
    });

    test('add new off: nothing added', () async {
      final p = await plan(
        snap([s]),
        snap([]),
        twoWayNewest.copyWith(addNew: false),
      );
      expect(p.changes, 0);
    });

    test('an item brings its parent along', () async {
      final parent = score('p', title: 'Real Book', pdfHash: 'book');
      final item = score('i', title: 'Autumn Leaves', parent: 'p');
      final p = await plan(snap([parent, item]), snap([]), twoWayNewest);
      expect([for (final o in p.there.ops) (o as PutScore).score.uid]..sort(), [
        'i',
        'p',
      ]);
    });

    test('a parent items still use is never deleted', () async {
      final parent = score('p', title: 'Real Book');
      final item = score('i', parent: 'p', at: 10);
      final p = await plan(
        snap([parent, item]),
        snap([], gone: {'p': t(9)}),
        twoWayNewest.copyWith(addNew: false),
      );
      expect(p.here.ops.whereType<TrashScore>(), isEmpty);
    });
  });

  group('matching', () {
    test('the same PDF under different uids is one score', () async {
      final p = await plan(
        snap([score('aaa', pdfHash: 'same')]),
        snap([score('bbb', pdfHash: 'same')]),
        twoWayNewest,
      );
      expect(p.there.ops.whereType<ReUid>().single.to, 'aaa');
      expect(p.there.ops.whereType<PutScore>(), isEmpty);
    });

    test('an item goes on with the uid its score gets', () async {
      final item = score('i', parent: 'bbb');
      final p = await plan(
        snap([score('aaa', pdfHash: 'same')]),
        snap([score('bbb', pdfHash: 'same'), item]),
        twoWayNewest,
      );
      final sent = (p.here.ops.single as PutScore).score;
      expect(sent.parent, 'aaa');
      final doc = sent.sections[ScoreSection.document]!;
      expect(((doc.data! as Map)['item'] as Map)['parent'], 'aaa');
      expect(doc.at, item.sections[ScoreSection.document]!.at);
    });

    test('several candidates: asks which', () async {
      final p = await plan(
        snap([score('aaa', pdfHash: 'same')]),
        snap([score('b1', pdfHash: 'same'), score('b2', pdfHash: 'same')]),
        twoWayNewest,
        asker: _Asker([]),
      );
      expect(p.there.ops.whereType<ReUid>().single.from, 'b2');
    });
  });

  group('setlists', () {
    SideGroup list(String name, List<String> uids, int day) => SideGroup(
      uid: 'L',
      name: name,
      at: t(day),
      data: {
        'name': name,
        'notes': '',
        'entries': [
          for (final u in uids) {'u': u, 't': u},
        ],
      },
    );

    test('newest running order wins', () async {
      final p = await plan(
        Snapshot(
          setlists: {
            'L': list('Gig', ['a', 'b'], 1),
          },
        ),
        Snapshot(
          setlists: {
            'L': list('Gig', ['b', 'a'], 2),
          },
        ),
        twoWayNewest,
      );
      expect(p.here.ops.single, isA<PutGroup>());
    });

    test(
      'a setlist waiting for a score goes on with the uid it gets',
      () async {
        final p = await plan(
          Snapshot(
            scores: {'aaa': score('aaa', pdfHash: 'same')},
            setlists: {
              'L': list('Gig', ['bbb'], 1),
            },
          ),
          Snapshot(
            scores: {'bbb': score('bbb', pdfHash: 'same')},
            setlists: {
              'L': list('Gig', ['bbb'], 1),
            },
          ),
          twoWayNewest,
        );
        final here = p.here.ops.whereType<ReUid>().single;
        expect((here.from, here.to), ('bbb', 'aaa'));
        final there = p.there.ops.whereType<ReUid>().single;
        expect((there.from, there.to), ('bbb', 'aaa'));
        expect([...p.here.ops, ...p.there.ops].whereType<PutGroup>(), isEmpty);
      },
    );

    test('a renamed score does not change the setlist', () {
      final a = SideGroup(
        uid: 'L',
        name: 'Gig',
        at: t(1),
        data: {
          'entries': [
            {'u': 'a', 't': 'Old'},
          ],
        },
      );
      final b = SideGroup(
        uid: 'L',
        name: 'Gig',
        at: t(2),
        data: {
          'entries': [
            {'u': 'a', 't': 'New'},
          ],
        },
      );
      expect(a.key, b.key);
    });

    test('older versions of the app find a recovered setlist newer than its '
        'deletion', () {
      final edited = DateTime.utc(2026, 12, 1);
      final back = DateTime.utc(2026, 12, 9);
      final j = SideGroup(
        uid: 'l',
        name: 'Gig',
        at: edited,
        recovered: back,
        data: const {},
      ).toJson();
      expect(j['at'], back.toIso8601String());
      final read = SideGroup.fromJson('l', j);
      expect((read.at, read.recovered), (edited, back));
    });

    test('groups off: setlists left alone', () async {
      final p = await plan(
        Snapshot(
          setlists: {
            'L': list('Gig', ['a'], 1),
          },
        ),
        Snapshot(),
        twoWayNewest.copyWith(groups: false),
      );
      expect(p.changes, 0);
    });
  });

  test('a plan survives the wire', () async {
    final p = await plan(snap([score('a')]), snap([]), twoWayNewest);
    final back = SidePlan.fromJson(p.there.toJson());
    expect((back.ops.single as PutScore).score.uid, 'a');
    expect(back.files.keys, ['p']);
  });

  group('a library\'s setlist folders', () {
    SideGroup library(String name, int day, {int? arranged, String? folder}) =>
        SideGroup(
          uid: 'M',
          name: name,
          at: t(day),
          data: {
            'name': name,
            if (arranged != null)
              libraryFoldersKey: {
                'kept': [folder],
                'places': <String, Object?>{},
                'at': t(arranged).toIso8601String(),
              },
          },
        );
    Future<SyncPlan> sync(SideGroup a, SideGroup b, [MergeAsker? asker]) =>
        plan(
          Snapshot(libraries: {'M': a}),
          Snapshot(libraries: {'M': b}),
          asker == null
              ? twoWayNewest
              : const SyncOptions(
                  direction: SyncDirection.twoWay,
                  rule: MergeRule.ask,
                ),
          asker: asker,
        );
    Object? kept(SideGroup g) => (g.data[libraryFoldersKey]! as Map)['kept'];

    test('settle by their own date, apart from the name', () async {
      // Named last here, arranged last there.
      final p = await sync(
        library('New', 5, arranged: 1, folder: 'Old'),
        library('Was', 2, arranged: 6, folder: 'Gigs'),
      );
      final here = (p.here.ops.single as PutGroup).group;
      final there = (p.there.ops.single as PutGroup).group;
      for (final g in [here, there]) {
        expect(g.name, 'New');
        expect(g.at, t(5));
        expect(kept(g), ['Gigs']);
      }
    });

    test('a side that never arranged takes the other\'s', () async {
      final p = await sync(
        library('Mine', 9),
        library('Mine', 1, arranged: 2, folder: 'Gigs'),
      );
      expect(p.there.ops, isEmpty);
      expect(kept((p.here.ops.single as PutGroup).group), ['Gigs']);
    });

    test('are never asked about', () async {
      final asker = _Asker([]);
      final p = await sync(
        library('Mine', 1, arranged: 3, folder: 'Mine'),
        library('Mine', 1, arranged: 2, folder: 'Yours'),
        asker,
      );
      expect(asker.asked, isEmpty);
      expect(p.here.ops, isEmpty);
      expect(kept((p.there.ops.single as PutGroup).group), ['Mine']);
    });
  });
}
