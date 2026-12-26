import 'package:encore_sheets/core/models/score_section.dart';
import 'package:encore_sheets/features/sync/model/snapshot.dart';
import 'package:encore_sheets/features/sync/model/sync_options.dart';
import 'package:encore_sheets/features/sync/model/sync_plan.dart';
import 'package:flutter_test/flutter_test.dart';

import 'sides.dart';

/// Two devices with recordings of the same name and length, that sync
/// through a folder, now and then without the files: page turns only ever go
/// with the recording they were learned on.
void main() {
  const audio = ScoreSection.audio;

  /// The score with [pages] and recording [file], and page turns learned on
  /// it.
  SideScore piece(
    String file, {
    required int turn,
    required int at,
    String pages = 'p',
    int pagesAt = 1,
  }) => score(
    'a',
    pdfHash: pages,
    times: {audio: at, ScoreSection.document: pagesAt},
    parts: {
      audio: {
        'name': 'Take 1',
        'ms': 9,
        'cues': [
          {'page': turn, 'at': 5, 'of': file},
        ],
        'file': FileRef(hash: file, size: 1).toJson(),
      },
    },
  );

  Map<Object?, Object?>? track(Snapshot s) =>
      s.scores['a']?.sections[audio]?.data as Map?;
  Object? turns(Snapshot s) => track(s)?['cues'];
  Set<Object?> learnedOn(Snapshot s) => {
    for (final c in (track(s)?['cues'] as List?) ?? const []) (c as Map)['of'],
  };

  final ways = [
    for (final direction in SyncDirection.values)
      for (final files in [false, true])
        SyncOptions(direction: direction, audio: files),
  ];

  for (final same in [false, true]) {
    for (final newPages in [false, true]) {
      for (final hereLater in [false, true]) {
        test('${same ? 'the same recording' : 'another one'}'
            '${newPages ? ', with other pages' : ''}, changed '
            '${hereLater ? 'later' : 'before'}', () {
          final theirs = same ? 'x' : 'y';
          for (final o in ways) {
            final reason = '${o.toJson()}';
            final sides = [
              snap([
                piece(
                  'x',
                  turn: 2,
                  at: 5,
                  pages: newPages ? 'q' : 'p',
                  pagesAt: 5,
                ),
              ]),
              snap([piece(theirs, turn: 7, at: hereLater ? 9 : 3)]),
              // One that has no recording, only the score.
              snap([score('a')]),
            ];
            var folder = Snapshot();
            void run(int i, [SyncOptions options = const SyncOptions()]) {
              final r = sync(sides[i], folder, options: options, folder: true);
              sides[i] = r.here;
              folder = r.there;
              for (final (n, s) in [...sides, folder].indexed) {
                final file = s.scores['a']?.audio?.hash;
                expect(
                  {?file},
                  containsAll(learnedOn(s)),
                  reason: '$n $reason',
                );
              }
            }

            run(0);
            run(1, o);
            run(1, o);
            for (final i in [2, 0, 1, 0, 1]) {
              run(i);
            }
            expect(turns(sides[0]), turns(sides[1]), reason: reason);
          }
        });
      }
    }
  }

  test('put on without knowing of the one there, both stay there', () {
    Snapshot playing(String? file, int at) => snap([
      score(
        'a',
        parts: {
          audio: file == null
              ? null
              : {
                  'name': file,
                  'ms': 9,
                  'file': FileRef(hash: file, size: 1).toJson(),
                },
        },
        times: {audio: at},
      ),
    ]);
    bool keeps(SidePlan p) => (p.ops.single as PutScore).keepsTrack;
    final none = both(playing(null, 1));
    final apart = plan(
      edited(none.here, playing('x', 5)),
      edited(none.there, playing('y', 7)),
    );
    expect(keeps(apart.here), isTrue);
    expect(apart.there.ops, isEmpty);
    expect(keeps(SidePlan.fromJson(apart.here.toJson())), isTrue);
    // Replaced on purpose, or taken off.
    final x = both(playing('x', 1));
    for (final now in ['y', null]) {
      final p = plan(x.here, edited(x.there, playing(now, 7)));
      expect(keeps(p.here), isFalse);
    }
  });
}
