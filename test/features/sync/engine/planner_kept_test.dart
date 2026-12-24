import 'package:encore_sheets/core/models/score_section.dart';
import 'package:encore_sheets/features/sync/engine/planner.dart';
import 'package:encore_sheets/features/sync/engine/snapshot_ops.dart';
import 'package:encore_sheets/features/sync/model/snapshot.dart';
import 'package:encore_sheets/features/sync/model/sync_memory.dart';
import 'package:encore_sheets/features/sync/model/sync_options.dart';
import 'package:encore_sheets/features/sync/model/sync_plan.dart';
import 'package:flutter_test/flutter_test.dart';

import 'planner_test.dart' show score, snap, t, twoWayNewest;

SideGroup setlist(List<Map<String, Object?>> entries, int at) => SideGroup(
  uid: 'l',
  name: 'Gig',
  at: t(at),
  data: {'notes': '', 'entries': entries},
);

Snapshot withList(SideGroup l) => Snapshot(setlists: {l.uid: l});

void main() {
  group('tracks when files are not sent', () {
    final o = twoWayNewest.copyWith(audio: AudioMode.noTransfer);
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

    test('a device without the file never takes the track off', () async {
      for (final at in [1, 9]) {
        final p = await Planner(
          snap([piece(null, at)]),
          snap([piece(track, 5)]),
          o,
        ).run();
        expect(p.changes, 0);
      }
    });

    test('a folder gets its settings, and gives them to no device '
        'without it', () async {
      final here = snap([piece(track, 5)]);
      final folder = snap([piece(null, 9)]);
      final p = await Planner(here, folder, o, thereIsFolder: true).run();
      expect(p.here.ops, isEmpty);
      applyToSnapshot(folder, p.there);
      final data = folder.scores['a']!.sections[ScoreSection.audio]!.data;
      expect(data, {'name': 'Take', 'ms': 9});
      final other = await Planner(
        snap([piece(null, 1)]),
        folder,
        o,
        thereIsFolder: true,
      ).run();
      expect(other.changes, 0);
    });

    test('another recording keeps its own name and page turns', () async {
      Map<String, Object?> other(String name, String hash) => {
        'name': name,
        'ms': 5,
        'file': FileRef(hash: hash, size: 1).toJson(),
      };
      for (final at in [1, 9]) {
        for (final name in ['Better take', 'Take']) {
          final p = await Planner(
            snap([piece(other(name, 'h2'), at)]),
            snap([piece(track, 5)]),
            o,
          ).run();
          expect(p.changes, 0);
        }
        // A folder says which one is the last, without the file.
        final folder = snap([
          piece({'name': 'Take', 'ms': 9}, 5),
        ]);
        final p = await Planner(
          snap([piece(other('Better take', 'h2'), at)]),
          folder,
          o,
          thereIsFolder: true,
        ).run();
        expect(p.here.ops, isEmpty);
        applyToSnapshot(folder, p.there);
        expect(
          folder.scores['a']!.sections[ScoreSection.audio]!.data,
          at == 9
              ? {'name': 'Better take', 'ms': 5}
              : {'name': 'Take', 'ms': 9},
        );
      }
      // The same one, renamed.
      final p = await Planner(
        snap([
          piece({...track, 'name': 'First take'}, 9),
        ]),
        snap([piece(track, 5)]),
        o,
      ).run();
      expect(p.there.ops, hasLength(1));
    });
  });

  group("empty slots' notes when notes don't sync", () {
    final o = twoWayNewest.copyWith(notes: false);
    Future<List<Object?>> notesAfter(List<Map<String, Object?>> theirs) async {
      final here = withList(
        setlist([
          {'u': 'a', 't': 'A'},
          {'n': 'Solo'},
          {'u': 'b', 't': 'B'},
          {'n': 'Duet'},
        ], 1),
      );
      final p = await Planner(here, withList(setlist(theirs, 2)), o).run();
      applyToSnapshot(here, p.here);
      return [for (final e in here.setlists['l']!.entries) e['n'] ?? e['u']];
    }

    test('stay on a setlist reordered elsewhere', () async {
      expect(
        await notesAfter([
          {'u': 'b', 't': 'B'},
          {'n': ''},
          {'n': 'theirs'},
          {'u': 'a', 't': 'A'},
        ]),
        ['b', 'Solo', 'Duet', 'a'],
      );
    });

    test('follow their slot when another was filled', () async {
      expect(
        await notesAfter([
          {'u': 'a', 't': 'A'},
          {'u': 'c', 't': 'C'},
          {'u': 'b', 't': 'B'},
          {'n': ''},
        ]),
        ['a', 'c', 'b', 'Duet'],
      );
    });
  });

  test('a deleted setlist unchanged since the last sync stays deleted, '
      'whatever the clocks say', () async {
    final list = setlist([
      {'u': 'a', 't': 'A'},
    ], 9);
    final gone = Snapshot(goneSetlists: {'l': t(2)});
    final memory = SyncMemory(
      groups: {
        SyncMemory.groupPart(GroupKind.setlist, 'l'): groupKeyOf(
          GroupKind.setlist,
          list,
        ),
      },
    );
    Future<SyncPlan> plan(SideGroup l) =>
        Planner(withList(l), gone, twoWayNewest, memory: memory).run();
    final p = await plan(list);
    final op = p.here.ops.single as DeleteGroup;
    expect(op.at.isAfter(list.at), isTrue);
    expect(p.byClock, isEmpty);
    final edited = await plan(setlist([], 9));
    expect(edited.here.ops, isEmpty);
    expect(edited.byClock, hasLength(1));
  });
}
