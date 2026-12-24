import 'dart:async';
import 'dart:io';

import 'package:encore_sheets/core/library/library.dart';
import 'package:encore_sheets/core/storage/app_storage.dart';
import 'package:encore_sheets/features/sync/engine/plan_filter.dart';
import 'package:encore_sheets/features/sync/engine/planner.dart';
import 'package:encore_sheets/features/sync/engine/planner_options.dart';
import 'package:encore_sheets/features/sync/local/local_side.dart';
import 'package:encore_sheets/features/sync/model/snapshot.dart';
import 'package:encore_sheets/features/sync/model/sync_options.dart';
import 'package:encore_sheets/features/sync/model/sync_plan.dart';
import 'package:flutter_test/flutter_test.dart';

/// A library of [n] scores, each with its own small PDF, bookmarks and
/// ink, saved in [dir].
Future<void> bigLibrary(Directory dir, int n) async {
  AppStorage.reset();
  await AppStorage.init(dir: dir);
  final scores = <Map<String, Object?>>[];
  for (var i = 1; i <= n; i++) {
    final f = AppStorage.file('scores/$i.pdf');
    f.parent.createSync(recursive: true);
    f.writeAsBytesSync([
      ...'score $i '.codeUnits,
      ...List.generate(4000, (b) => b % 251),
    ]);
    scores.add({
      'id': i,
      'title': 'Piece $i',
      'file': 'scores/$i.pdf',
      'uid': 'u$i',
      'addedAt': '2026-01-01T00:00:00.000',
    });
    AppStorage.write('marks/$i', {
      'bookmarks': [
        {'title': 'Coda', 'page': 2},
      ],
    });
    AppStorage.write('ink/$i', {
      '0': [
        for (var k = 0; k < 20; k++)
          {
            'k': 'pen',
            'l': 0,
            'c': 4278190080,
            'w': 2.0,
            'p': [for (var p = 0; p < 40; p++) p / 40],
          },
      ],
    });
  }
  await AppStorage.flush();
  await Library.load();
  await Library.replaceWith(Library.fromJson({'scores': scores}));
}

void main() {
  test('2,000 scores: read off the main isolate, planned quickly', () async {
    final tmp = Directory.systemTemp.createTempSync('encore-scale-');
    addTearDown(() async {
      await AppStorage.flush();
      await Library.close();
      AppStorage.reset();
      tmp.deleteSync(recursive: true);
    });
    await bigLibrary(tmp, 2000);

    // The main isolate keeps ticking while the library is read.
    var ticks = 0;
    final timer = Timer.periodic(
      const Duration(milliseconds: 10),
      (_) => ticks++,
    );
    final watch = Stopwatch()..start();
    var progressCalls = 0;
    final snap = await LocalSide().snapshot(onScore: (_, _) => progressCalls++);
    final readMs = watch.elapsedMilliseconds;
    timer.cancel();
    expect(snap.scores, hasLength(2000));
    expect(progressCalls, greaterThan(0));
    // Blocked, it would barely tick; free, it ticks every ~10 ms.
    expect(ticks, greaterThan(readMs ~/ 100));

    // A second read uses the remembered fingerprints.
    watch.reset();
    await LocalSide().snapshot();
    expect(watch.elapsedMilliseconds, lessThan(readMs * 2 + 2000));

    // Planning against an empty side, and leaving scores out, stay quick.
    watch.reset();
    final plan = await Planner(
      snap,
      Snapshot(),
      const PlannerOptions(
        direction: SyncDirection.twoWay,
        rule: MergeRule.newest,
      ),
    ).run();
    // Every score, and the library they're in.
    expect(plan.there.changes, 2001);
    final filtered = withoutLeftOut(plan, {
      for (var i = 1; i <= 500; i++)
        (side: SyncSide.there, lane: Lane.newScores, uid: 'u$i'),
    });
    expect(filtered.there.changes, 1501);
    expect(filtered.there.files, hasLength(1500));
    // ignore: avoid_print
    print(
      'read ${readMs}ms, ticks $ticks, plan+filter ${watch.elapsedMilliseconds}ms',
    );
    expect(watch.elapsedMilliseconds, lessThan(5000));
  }, timeout: const Timeout(Duration(minutes: 3)));
}
