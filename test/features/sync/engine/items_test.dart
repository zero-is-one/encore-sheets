import 'package:encore_sheets/core/models/score_section.dart';
import 'package:encore_sheets/features/sync/model/snapshot.dart';
import 'package:encore_sheets/features/sync/model/sync_options.dart';
import 'package:encore_sheets/features/sync/model/sync_plan.dart';
import 'package:flutter_test/flutter_test.dart';

import 'sides.dart';

/// Every small part is settled on its own: what two devices changed since
/// they last synced.
void main() {
  /// Score "a" with [details] and [marks], edited on day [at].
  Snapshot piece(
    Map<String, Object?> details,
    int at, {
    Map<String, Object?> marks = const {},
  }) => snap([
    score(
      'a',
      parts: {
        ScoreSection.details: {'title': 'Piece', ...details, 'marks': marks},
      },
      times: {ScoreSection.details: at},
    ),
  ]);

  /// Both sides after a sync of what two devices made of [base].
  Synced meet(Snapshot base, Snapshot here, Snapshot there) {
    final r = both(base);
    final out = sync(edited(r.here, here), edited(r.there, there));
    expect(plan(out.here, out.there).changes, 0);
    return out;
  }

  group('details', () {
    test('fields changed on two devices are both kept', () {
      final r = meet(
        piece({'composer': 'Bach'}, 1),
        piece({'composer': 'J. S. Bach'}, 5),
        piece({'composer': 'Bach', 'rating': 4}, 3),
      );
      for (final s in [r.here, r.there]) {
        expect(detailsOf(s)['composer'], 'J. S. Bach');
        expect(detailsOf(s)['rating'], 4);
      }
      expect(r.plan.byClock, isEmpty);
    });

    test('a value gone back to is the latest, not the one replaced before', () {
      final first = both(piece({'composer': 'Bach'}, 1));
      final changed = edited(first.here, piece({'composer': 'JS'}, 3));
      final base = sync(changed, first.there);
      final r = sync(
        edited(base.here, piece({'composer': 'Bach'}, 9)),
        edited(base.there, piece({'composer': 'Other'}, 5)),
      );
      for (final s in [r.here, r.there]) {
        expect(detailsOf(s)['composer'], 'Bach');
      }
      expect(plan(r.here, r.there).changes, 0);
    });

    test('a device that was away brings nothing old back, however often it '
        'was changed since', () {
      Snapshot by(String name, int at) => piece({'composer': name}, at);
      final start = both(by('First', 1));
      final away = sync(edited(start.here, by('Old', 2)), start.there).there;
      var now = away;
      for (var day = 3; day < 13; day++) {
        now = edited(now, by('Take $day', day));
      }
      now = edited(now, by('First', 13));
      final r = sync(now, away);
      for (final s in [r.here, r.there]) {
        expect(detailsOf(s)['composer'], 'First');
      }
    });

    test('a tag taken off stays off, one added comes', () {
      final r = meet(
        piece({
          'tags': ['Solo', 'Encore'],
        }, 5),
        piece({
          'tags': ['Encore'],
        }, 2),
        piece({
          'tags': ['Solo', 'Encore', 'New'],
        }, 9),
      );
      for (final s in [r.here, r.there]) {
        expect(detailsOf(s)['tags'], unorderedEquals(['Encore', 'New']));
      }
    });

    group('links', () {
      Snapshot linked(List<Object> labels, int at) => piece(
        {},
        at,
        marks: {
          if (labels.isNotEmpty)
            'links': [
              for (final l in labels) {'label': l, 'from': 0, 'to': 1},
            ],
        },
      );
      List<Object?> links(Snapshot s) => [
        for (final l
            in ((detailsOf(s)['marks']! as Map)['links'] as List?) ?? const [])
          (l as Map)['label'],
      ];

      test('put in another order here, one added there', () {
        final r = meet(
          linked(['A', 'B', 'C'], 1),
          linked(['C', 'A', 'B'], 5),
          linked(['A', 'B', 'New', 'C'], 3),
        );
        for (final s in [r.here, r.there]) {
          expect(links(s), ['C', 'A', 'B', 'New']);
        }
      });

      test('one changed keeps its place on the other device, whatever is '
          'changed there next', () {
        final r = meet(
          linked(['A', 'B', 'C'], 1),
          linked(['A', 'B!', 'C'], 5),
          linked(['A', 'B', 'C'], 1),
        );
        expect(links(r.there), ['A', 'B!', 'C']);
        final next = sync(
          r.here,
          edited(r.there, linked(['A', 'B!', 'C!'], 7)),
        );
        expect(links(next.here), ['A', 'B!', 'C!']);
        final none = sync(edited(next.here, linked([], 9)), next.there);
        expect(links(none.there), isEmpty);
        expect(plan(none.here, none.there).changes, 0);
      });

      test('from a version of the app that kept no order', () {
        Snapshot old(Snapshot s) => snap([
          for (final x in s.scores.values)
            x.copyWith(records: {...x.records!}..remove('order')),
        ]);
        final base = both(linked(['A', 'B'], 1));
        final now = edited(base.here, linked(['B', 'A'], 5));
        final r = sync(now, old(base.there));
        expect(links(r.there), ['B', 'A']);
        expect(plan(r.here, r.there).changes, 0);
        final match = sync(
          old(now),
          base.there,
          options: const SyncOptions(direction: SyncDirection.toOther),
        );
        expect(links(match.there), ['B', 'A']);
      });
    });

    test('a bookmark deleted here and one renamed there', () {
      Map<String, Object?> bookmarks(List<(String, int)> all) => {
        'bookmarks': [
          for (final (title, page) in all) {'title': title, 'start': page},
        ],
      };
      final r = meet(
        piece({}, 1, marks: bookmarks([('Coda', 0), ('Trio', 1)])),
        piece({}, 2, marks: bookmarks([('Trio', 1)])),
        piece({}, 9, marks: bookmarks([('Coda', 0), ('Trio II', 1)])),
      );
      for (final s in [r.here, r.there]) {
        final marks = (detailsOf(s)['marks']! as Map)['bookmarks'] as List;
        expect([for (final b in marks) (b as Map)['title']], ['Trio II']);
      }
    });
  });

  group('a track', () {
    Snapshot playing(
      String? name,
      int at, {
      int speed = 1,
      List<int> turns = const [],
    }) => snap([
      score(
        'a',
        parts: {
          ScoreSection.audio: name == null
              ? null
              : {
                  'name': name,
                  'ms': 9,
                  'speed': speed,
                  'cues': [
                    for (final p in turns) {'page': p, 'at': p},
                  ],
                  'file': FileRef(hash: name, size: 1).toJson(),
                },
        },
        times: {ScoreSection.audio: at},
      ),
    ]);
    Map<Object?, Object?>? audio(Snapshot s) =>
        s.scores['a']!.sections[ScoreSection.audio]!.data as Map?;

    test('keeps the page turns learned while its settings changed', () {
      final r = meet(
        playing('Old', 1, turns: [1]),
        playing('Old', 5, turns: [1], speed: 2),
        playing('Old', 9, turns: [1, 2]),
      );
      for (final s in [r.here, r.there]) {
        expect(audio(s)!['speed'], 2);
        expect(audio(s)!['cues'], hasLength(2));
      }
    });

    test('replaced or taken off, page turns learned since go with it', () {
      final base = playing('Old', 1, turns: [1]);
      final learned = playing('Old', 9, turns: [1, 2]);
      // The replaced one was the later known: it isn't the learned one's.
      final r = meet(base, playing('New', 5), learned);
      expect(audio(r.here)!['name'], 'New');
      expect(audio(r.here)!['cues'], isEmpty);
      expect(audio(meet(base, playing(null, 5), learned).there), isNull);
    });
  });

  group('setlists', () {
    Snapshot gig(
      List<Object> entries,
      int at, {
      String name = 'Gig',
      String notes = '',
      DateTime? recovered,
    }) => Snapshot(
      scores: {
        for (final u in ['a', 'b', 'c', 'd']) u: score(u, pdfHash: u),
      },
      setlists: {
        'L': SideGroup(
          uid: 'L',
          name: name,
          at: t(at),
          recovered: recovered,
          data: {
            'name': name,
            'notes': notes,
            'entries': [
              for (final e in entries)
                e is String ? {'u': e, 't': e} : {'n': '${(e as List).single}'},
            ],
          },
        ),
      },
    );
    List<Object?> order(Snapshot s) => [
      for (final e in s.setlists['L']!.entries) e['u'] ?? e['n'],
    ];

    test('scores added, taken out and moved on two devices', () {
      final r = meet(
        gig(['a', 'b', 'c'], 1),
        gig(['c', 'a', 'b'], 5),
        gig(['a', 'd', 'b'], 3),
      );
      for (final s in [r.here, r.there]) {
        expect(order(s), ['a', 'd', 'b']);
      }
    });

    test('named on one, notes and an empty slot on the other', () {
      final r = meet(
        gig(['a'], 1),
        gig(['a'], 5, name: 'Concert'),
        gig(
          [
            'a',
            ['Pause'],
          ],
          9,
          notes: 'Doors at 7',
        ),
      );
      for (final s in [r.here, r.there]) {
        expect(order(s), ['a', 'Pause']);
        expect(s.setlists['L']!.name, 'Concert');
        expect(s.setlists['L']!.data['notes'], 'Doors at 7');
      }
    });

    test('a renamed score does not change the setlist', () {
      SideGroup list(String title, int day) => SideGroup(
        uid: 'L',
        name: 'Gig',
        at: t(day),
        data: {
          'name': 'Gig',
          'entries': [
            {'u': 'a', 't': title},
          ],
        },
      );
      final p = plan(
        Snapshot(setlists: {'L': list('Old', 1)}),
        Snapshot(setlists: {'L': list('New', 2)}),
      );
      expect(p.changes, 0);
    });

    test('one waiting for a score goes on with the uid it gets', () {
      SideGroup list() => SideGroup(
        uid: 'L',
        name: 'Gig',
        at: t(1),
        data: {
          'name': 'Gig',
          'entries': [
            {'u': 'bbb', 't': 'B'},
          ],
        },
      );
      final p = plan(
        Snapshot(
          scores: {'aaa': score('aaa', pdfHash: 'same')},
          setlists: {'L': list()},
        ),
        Snapshot(
          scores: {'bbb': score('bbb', pdfHash: 'same')},
          setlists: {'L': list()},
        ),
      );
      final here = p.here.ops.whereType<ReUid>().single;
      expect((here.from, here.to), ('bbb', 'aaa'));
      final there = p.there.ops.whereType<ReUid>().single;
      expect((there.from, there.to), ('bbb', 'aaa'));
      expect([...p.here.ops, ...p.there.ops].whereType<PutGroup>(), isEmpty);
    });

    test('unchanged since, a deleted one stays deleted, unless it was '
        'recovered after', () {
      final base = both(gig(['a'], 9)).here;
      Snapshot without() => edited(
        base,
        Snapshot(scores: {...base.scores}, goneSetlists: {'L': t(2)}),
      );
      final p = plan(base, without());
      final op = p.here.ops.single as DeleteGroup;
      expect(op.at.isAfter(t(9)), isTrue);
      expect(p.byClock, isEmpty);
      // Its notes changed: it comes back there.
      final changed = edited(base, gig(['a'], 12, notes: 'Late'));
      expect(plan(changed, without()).there.ops.single, isA<PutGroup>());
      final back = edited(base, gig(['a'], 9, recovered: t(12)));
      expect(plan(back, without()).there.ops.single, isA<PutGroup>());
    });

    test('a side is dated by when it was recovered, and read back', () {
      final back = DateTime.utc(2026, 12, 9);
      final j = gig(['a'], 1, recovered: back).setlists['L']!.toJson();
      expect(j['at'], back.toIso8601String());
      final read = SideGroup.fromJson('L', j);
      expect((read.at, read.recovered), (t(1), back));
    });
  });
}
