import 'dart:io';

import 'package:encore_sheets/core/library/library.dart';
import 'package:encore_sheets/core/models/music_library.dart';
import 'package:encore_sheets/core/models/score_section.dart';
import 'package:encore_sheets/core/storage/backup.dart';
import 'package:encore_sheets/features/sync/model/sync_options.dart';
import 'package:encore_sheets/features/sync/model/sync_plan.dart';
import 'package:flutter_test/flutter_test.dart';

import 'devices.dart';

/// A new score that came without its library shows in the first one there,
/// and no other device hears of that.
void main() {
  late Devices d;
  setUp(() => d = Devices());
  tearDown(() => d.close());

  const mine = MusicLibrary.starterUid;
  late String band;

  /// A score of device a's library Band, on b without it.
  Future<void> sent() async {
    await d.on('a');
    await d.import();
    band = d.lib.addLibrary('Band').uid;
    d.lib
      ..setScoresInLibrary([d.score.id], band, on: true)
      ..setScoresInLibrary([d.score.id], mine, on: false);
    await d.sync();
    await d.on('b');
    d.lib.addLibrary('Own');
    await d.sync(
      leftOut: [(side: SyncSide.here, lane: Lane.groups, uid: band)],
    );
    d.lib.switchLibrary(mine);
    expect(d.lib.libraryByUid(band), isNull);
    expect(d.lib.visibleScores, [d.score]);
  }

  for (final direction in [SyncDirection.toOther, SyncDirection.twoWay]) {
    test('also when it sends all of its own (${direction.name})', () async {
      await sent();
      d.lib.update(d.score.copyWith(title: 'New'));
      await d.sync(
        options: Devices.usual.copyWith(direction: direction, delete: false),
      );
      for (final name in ['a', 'c', 'b', 'a']) {
        await d.on(name);
        await d.sync();
        expect(d.score.title, 'New');
        expect(d.score.libraries, [band], reason: name);
        expect(d.lib.showsIn(d.score, mine), isFalse, reason: name);
      }
    });
  }

  test('nor when a backup made there is merged on another', () async {
    await sent();
    final file = File('${d.tmp.path}/backup.zip');
    await Backups.writeFull(file);
    await d.on('c');
    d.lib.addLibrary('Third');
    await d.merge(file, options: SyncRules.defaults(SyncMode.backup));
    expect(d.score.libraries, [band]);
    expect(d.lib.showsIn(d.score, mine), isTrue);
    await d.sync();
    await d.on('a');
    await d.sync();
    expect(d.score.libraries, [band]);
  });

  test('until the user puts it somewhere', () async {
    await sent();
    d.lib.setScoresInLibrary([d.score.id], mine, on: true);
    for (final name in ['b', 'a', 'b']) {
      await d.on(name);
      await d.sync();
    }
    expect(d.score.libraries, unorderedEquals([mine, band]));
    expect(d.score.editedAt(ScoreSection.groups).year, isNot(1970));
  });
}
