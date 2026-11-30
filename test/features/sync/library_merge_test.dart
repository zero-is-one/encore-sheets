import 'dart:convert';

import 'package:encore_sheets/features/sync/library_merge.dart';
import 'package:flutter_test/flutter_test.dart';

final _t0 = DateTime.utc(2026, 11, 1, 12);
DateTime _at(int minutes) => _t0.add(Duration(minutes: minutes));

SyncItem _score(
  String uid,
  int minutes, {
  String title = 'Score',
  String pdf = 'pdf1',
  int? deletedMinutes,
}) => SyncItem(
  uid: uid,
  updatedAt: _at(minutes),
  deletedAt: deletedMinutes == null ? null : _at(deletedMinutes),
  data: {'title': title},
  pdf: pdf,
);

SyncItem _setlist(String uid, int minutes, List<String> scores) => SyncItem(
  uid: uid,
  updatedAt: _at(minutes),
  data: {'name': 'Set', 'scores': scores},
);

SyncManifest _m({
  List<SyncItem> scores = const [],
  List<SyncItem> sets = const [],
}) => SyncManifest(
  scores: {for (final s in scores) s.uid: s},
  setlists: {for (final s in sets) s.uid: s},
);

void main() {
  group('mergeLibraries', () {
    test('identical libraries change nothing', () {
      final a = _m(
        scores: [_score('x', 0)],
        sets: [
          _setlist('l', 0, ['x']),
        ],
      );
      final b = _m(
        scores: [_score('x', 0)],
        sets: [
          _setlist('l', 0, ['x']),
        ],
      );
      final p = mergeLibraries(a, b);
      expect(p.localChanged, isFalse);
      expect(p.remoteChanged, isFalse);
      expect(p.uploadPdfs, isEmpty);
      expect(p.downloadPdfs, isEmpty);
    });

    test('edit on this device only: sent, nothing taken', () {
      final local = _m(scores: [_score('x', 5, title: 'New')]);
      final remote = _m(scores: [_score('x', 0, title: 'Old')]);
      final p = mergeLibraries(local, remote);
      expect(p.localChanged, isFalse);
      expect(p.remoteChanged, isTrue);
      expect(p.merged.scores['x']!.data['title'], 'New');
      // Same PDF: not uploaded again.
      expect(p.uploadPdfs, isEmpty);
    });

    test('edit on the other device only: taken', () {
      final local = _m(scores: [_score('x', 0, title: 'Old')]);
      final remote = _m(scores: [_score('x', 5, title: 'New')]);
      final p = mergeLibraries(local, remote);
      expect(p.applyScores.single.data['title'], 'New');
      expect(p.remoteChanged, isFalse);
      expect(p.downloadPdfs, isEmpty);
    });

    test('both edited: the newer wins, whichever side', () {
      final a = _m(scores: [_score('x', 5, title: 'A')]);
      final b = _m(scores: [_score('x', 9, title: 'B')]);
      final onA = mergeLibraries(a, b);
      expect(onA.applyScores.single.data['title'], 'B');
      expect(onA.merged.scores['x']!.data['title'], 'B');
      final onB = mergeLibraries(b, a);
      expect(onB.localChanged, isFalse);
      expect(onB.merged.scores['x']!.data['title'], 'B');
    });

    test('equal times: both devices pick the same winner', () {
      final a = _m(scores: [_score('x', 5, title: 'A')]);
      final b = _m(scores: [_score('x', 5, title: 'B')]);
      final onA = mergeLibraries(a, b).merged.scores['x']!.data['title'];
      final onB = mergeLibraries(b, a).merged.scores['x']!.data['title'];
      expect(onA, onB);
    });

    test('edits to different items are all kept', () {
      final a = _m(
        scores: [
          _score('x', 5, title: 'X new'),
          _score('y', 0),
        ],
      );
      final b = _m(
        scores: [
          _score('x', 0),
          _score('y', 7, title: 'Y new'),
        ],
      );
      final p = mergeLibraries(a, b);
      expect(p.merged.scores['x']!.data['title'], 'X new');
      expect(p.merged.scores['y']!.data['title'], 'Y new');
      expect(p.applyScores.map((i) => i.uid), ['y']);
      expect(p.remoteChanged, isTrue);
    });

    test('deleted here after the other device edited: deletion wins', () {
      final local = _m(scores: [_score('x', 0, deletedMinutes: 10)]);
      final remote = _m(scores: [_score('x', 5, title: 'Edited')]);
      final p = mergeLibraries(local, remote);
      expect(p.merged.scores['x']!.deleted, isTrue);
      expect(p.applyScores, isEmpty);
      expect(p.remoteChanged, isTrue);
    });

    test('deleted on the other device after an edit here: goes to Trash', () {
      final local = _m(scores: [_score('x', 5, title: 'Edited')]);
      final remote = _m(scores: [_score('x', 0, deletedMinutes: 10)]);
      final p = mergeLibraries(local, remote);
      expect(p.trashScores.single.uid, 'x');
      expect(p.trashScores.single.stamp, _at(10));
    });

    test('edited here after the other device deleted: the edit wins', () {
      final local = _m(scores: [_score('x', 15, title: 'Edited')]);
      final remote = _m(scores: [_score('x', 0, deletedMinutes: 10)]);
      final p = mergeLibraries(local, remote);
      expect(p.trashScores, isEmpty);
      expect(p.merged.scores['x']!.deleted, isFalse);
      // The folder keeps deleted scores' PDFs: not sent again.
      expect(p.uploadPdfs, isEmpty);
    });

    test('edited elsewhere after deletion here: brought back', () {
      final local = _m(scores: [_score('x', 0, deletedMinutes: 10)]);
      final remote = _m(scores: [_score('x', 15, title: 'Edited')]);
      final p = mergeLibraries(local, remote);
      expect(p.applyScores.single.data['title'], 'Edited');
    });

    test('deleted on both: nothing to do', () {
      final local = _m(scores: [_score('x', 0, deletedMinutes: 10)]);
      final remote = _m(scores: [_score('x', 0, deletedMinutes: 12)]);
      final p = mergeLibraries(local, remote);
      expect(p.localChanged, isFalse);
      expect(p.merged.scores['x']!.deleted, isTrue);
    });

    test('new items on both sides: each gets the other\'s', () {
      final local = _m(scores: [_score('a', 1, pdf: 'pa')]);
      final remote = _m(scores: [_score('b', 2, pdf: 'pb')]);
      final p = mergeLibraries(local, remote);
      expect(p.applyScores.single.uid, 'b');
      expect(p.downloadPdfs, ['b']);
      expect(p.uploadPdfs, ['a']);
      expect(p.merged.scores.keys, containsAll(['a', 'b']));
    });

    test('a deletion the other side never had is only recorded', () {
      final p = mergeLibraries(
        _m(),
        _m(scores: [_score('x', 0, deletedMinutes: 3)]),
      );
      expect(p.localChanged, isFalse);
      expect(p.merged.scores['x']!.deleted, isTrue);
    });

    test('a changed PDF is downloaded with the newer details', () {
      final local = _m(scores: [_score('x', 0, pdf: 'old')]);
      final remote = _m(scores: [_score('x', 4, pdf: 'new')]);
      final p = mergeLibraries(local, remote);
      expect(p.downloadPdfs, ['x']);
    });

    test('without PDFs, nothing is uploaded and the remote PDF stays', () {
      final local = _m(
        scores: [
          _score('x', 5, pdf: 'new'),
          _score('y', 1),
        ],
      );
      final remote = _m(scores: [_score('x', 0, pdf: 'old')]);
      final p = mergeLibraries(local, remote, sendPdfs: false);
      expect(p.uploadPdfs, isEmpty);
      expect(p.merged.scores['x']!.pdf, 'old');
      expect(p.merged.scores['y']!.pdf, isNull);
    });

    test('setlist referencing a score new from the other side', () {
      final local = _m(scores: [_score('a', 0)]);
      final remote = _m(
        scores: [
          _score('a', 0),
          _score('b', 3, pdf: 'pb'),
        ],
        sets: [
          _setlist('l', 3, ['a', 'b']),
        ],
      );
      final p = mergeLibraries(local, remote);
      expect(p.applyScores.single.uid, 'b');
      expect(p.applySetlists.single.data['scores'], ['a', 'b']);
    });

    test('setlist deleted elsewhere after an edit here is removed', () {
      final local = _m(
        sets: [
          _setlist('l', 2, ['a']),
        ],
      );
      final remote = _m(
        sets: [SyncItem(uid: 'l', updatedAt: _at(0), deletedAt: _at(6))],
      );
      final p = mergeLibraries(local, remote);
      expect(p.deleteSetlists.single.uid, 'l');
    });

    test('only the update time differs: merged keeps the newer time', () {
      final local = _m(scores: [_score('x', 9)]);
      final remote = _m(scores: [_score('x', 1)]);
      final p = mergeLibraries(local, remote);
      expect(p.localChanged, isFalse);
      expect(p.remoteChanged, isTrue);
      expect(p.merged.scores['x']!.updatedAt, _at(9));
    });
  });

  test('a manifest survives JSON', () {
    final m = _m(
      scores: [_score('x', 1), _score('y', 0, deletedMinutes: 2)],
      sets: [
        _setlist('l', 1, ['x']),
      ],
    );
    final back = SyncManifest.fromJson(
      (jsonDecode(jsonEncode(m.toJson())) as Map).cast(),
    );
    expect(back.scores['x']!.contentKey, m.scores['x']!.contentKey);
    expect(back.scores['y']!.deleted, isTrue);
    expect(back.setlists['l']!.data['scores'], ['x']);
    expect(back.scores['x']!.updatedAt, _at(1));
  });

  test('content keys ignore map key order', () {
    final a = SyncItem(uid: 'x', updatedAt: _t0, data: {'a': 1, 'b': 2});
    final b = SyncItem(uid: 'x', updatedAt: _t0, data: {'b': 2, 'a': 1});
    expect(a.contentKey, b.contentKey);
  });

  test('untrackedEdits finds content changed without a newer time', () {
    final base = <String, SyncBase>{
      'x': (key: _score('x', 0).contentKey, updatedAt: _at(0)),
      'y': (key: _score('y', 0).contentKey, updatedAt: _at(0)),
      'z': (key: _score('z', 0).contentKey, updatedAt: _at(0)),
    };
    final items = {
      'x': _score('x', 0, title: 'Marks changed'),
      'y': _score('y', 0),
      'z': _score('z', 4, title: 'Stamped edit'),
      'n': _score('n', 0, title: 'New'),
    };
    expect(untrackedEdits(items, base), ['x']);
  });
}
