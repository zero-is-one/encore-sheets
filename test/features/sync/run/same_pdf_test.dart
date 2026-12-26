import 'dart:ui';

import 'package:encore_sheets/core/library/library.dart';
import 'package:encore_sheets/core/models/score.dart';
import 'package:encore_sheets/core/storage/app_storage.dart';
import 'package:encore_sheets/core/storage/draft_folder.dart';
import 'package:encore_sheets/features/import/job/import_fingerprints.dart';
import 'package:encore_sheets/features/reader/marks/score_marks.dart';
import 'package:encore_sheets/features/sync/model/sync_options.dart';
import 'package:flutter_test/flutter_test.dart';

import 'devices.dart';

/// The same PDF imported on two devices, which a sync pairs.
void main() {
  late Devices d;
  setUp(() => d = Devices());
  tearDown(() => d.close());

  /// An import made [days] ago.
  Future<Score> imported(int days) async {
    final s = await d.import();
    final at = DateTime.now().subtract(Duration(days: days));
    d.lib.putSyncedScore(
      s.copyWith(updatedAt: at, edited: {for (final e in s.edited.keys) e: at}),
    );
    d.lib.syncApplied();
    return d.lib.byId(s.id);
  }

  Future<void> drawOn(Score s) async {
    AppStorage.write('ink/${s.id}', {
      '0': [
        {
          'k': 'pen',
          'l': 0,
          'c': 4278190080,
          'w': 2.0,
          'p': [0.1, 0.1, 0.2, 0.2],
        },
      ],
    });
    await AppStorage.flush();
  }

  test('what was entered wins over a later import never edited', () async {
    await d.on('a');
    final s = await imported(9);
    await drawOn(s);
    d.lib.updateAll([d.lib.byId(s.id).copyWith(composer: 'Bach', rating: 4)]);
    // Entered well before the other import.
    final edited = d.lib.byId(s.id);
    final then = DateTime.now().subtract(const Duration(days: 5));
    d.lib.putSyncedScore(
      edited.copyWith(
        edited: {
          for (final e in edited.edited.entries)
            e.key: e.value.isAfter(then) ? then : e.value,
        },
      ),
    );
    d.lib.syncApplied();
    await d.sync();

    await d.on('b');
    await imported(1);
    await d.sync();
    for (final name in ['b', 'a', 'b']) {
      await d.on(name);
      await d.sync();
      expect(d.score.composer, 'Bach', reason: name);
      expect(d.score.rating, 4, reason: name);
      final ink = AppStorage.read('ink/${d.score.id}')!;
      expect(ink['0'], hasLength(1), reason: name);
      expect(ink['layers'], isNull, reason: name);
    }
  });

  test('so does what was entered right after the import', () async {
    await d.on('a');
    final s = await d.import();
    await Future<void>.delayed(const Duration(milliseconds: 50));
    d.lib.update(d.lib.byId(s.id).copyWith(composer: 'Bach'));
    await d.sync();
    await d.on('b');
    await Future<void>.delayed(const Duration(milliseconds: 5));
    await d.import();
    for (final name in ['b', 'a']) {
      await d.on(name);
      await d.sync();
      expect(d.score.composer, 'Bach', reason: name);
    }
  });

  test('crops an older version dated after its import lose to it', () async {
    await d.on('a');
    final s = await imported(9);
    await Future<void>.delayed(const Duration(milliseconds: 5));
    d.lib.update(s.copyWith(composer: 'Bach', rating: 4));
    await d.sync();
    await d.on('b');
    final other = await d.import();
    ScoreMarks.of(other.id)
      ..crops[1] = const Rect.fromLTRB(0.1, 0.1, 0.9, 0.9)
      ..changed();
    await d.sync();
    expect(d.score.composer, 'Bach');
    expect(d.score.rating, 4);
  });

  test('what was entered right away wins over such an import, also when it '
      'has such crops itself', () async {
    Future<void> crop(Score s) async {
      ScoreMarks.of(s.id)
        ..crops[1] = const Rect.fromLTRB(0.1, 0.1, 0.9, 0.9)
        ..changed();
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }

    await d.on('a');
    final s = await d.import();
    await crop(s);
    d.lib.update(d.lib.byId(s.id).copyWith(composer: 'Bach'));
    await d.sync();
    await d.on('b');
    await crop(await d.import());
    for (final name in ['b', 'a']) {
      await d.on(name);
      await d.sync();
      expect(d.score.composer, 'Bach', reason: name);
    }
  });

  test('the import still knows it by the uid of the other device', () async {
    await d.on('a');
    final uid = (await d.import()).uid;
    await d.sync();
    await d.on('b');
    final mine = await d.import();
    expect(mine.uid, isNot(uid));
    ImportFingerprints(d.lib).remember('picked', mine, made: 'joined');
    await d.sync();
    expect(d.score.uid, uid);
    // Its pages aren't those of the file any more.
    await d.repage(d.score, Devices.music(200));
    final known = ImportFingerprints(d.lib);
    expect(known.known('picked')?.id, d.score.id);
    expect(known.madePdf('picked', d.score), 'joined');
    expect(known.remembered, {uid, 'joined'});
    expect(AppStorage.read('import-sources'), {
      'picked': uid,
      'picked pdf': 'joined',
      'picked pdf $uid': 'joined',
    });
  });

  for (final delete in [false, true]) {
    test(
      'stays one score when the first device ${delete ? 'deletes it' : ''
                'moves its pages'} before it hears of the other',
      () async {
        // The later one's uid would sort first.
        Future<void> importAs(String uid) async {
          d.lib.renameScoreUid((await d.import()).uid, uid);
          d.lib.syncApplied();
        }

        await d.on('a');
        await importAs('zz');
        await d.sync();
        await d.on('b');
        await importAs('aa');
        await d.sync();

        await d.on('a');
        if (delete) {
          d.lib.trashScores([d.score.id]);
        } else {
          await d.repage(d.score, Devices.music(200));
        }
        for (final name in ['a', 'b', 'a']) {
          await d.on(name);
          await d.sync();
          expect(d.lib.scores, hasLength(delete ? 0 : 1), reason: name);
          if (delete) continue;
          expect(d.pdfOf(d.score).readAsBytesSync(), Devices.music(200));
        }
      },
    );
  }

  test('stays one score when another device only sends to the '
      'folder', () async {
    await d.on('a');
    final uid = (await d.import()).uid;
    await d.sync();
    await d.on('b');
    await d.import();
    d.lib.update(d.score.copyWith(composer: 'Bach'));
    final toFolder = Devices.usual.copyWith(direction: SyncDirection.toOther);
    await d.sync(options: toFolder);
    expect(d.score.uid, uid);
    expect(d.score.composer, 'Bach');

    // The first device moves its pages before it hears of the other.
    await d.on('a');
    await d.repage(d.score, Devices.music(200));
    await d.sync();
    expect(d.score.uid, uid);
    expect(d.pdfOf(d.score).readAsBytesSync(), Devices.music(200));
    await d.on('b');
    await d.sync(options: toFolder);
    expect(d.lib.scores, hasLength(1));
    await d.on('a');
    await d.sync();
    expect(d.lib.scores, hasLength(1));
  });

  test('its unsaved page order is still of that PDF', () async {
    await d.on('a');
    d.lib.renameScoreUid((await d.import()).uid, 'zz');
    d.lib.syncApplied();
    final before = d.score;
    final shown = documentDate(before);
    await DraftFolder.pagesOf(before.id).put(const {'of': 'pages'});
    await d.on('b');
    d.lib.renameScoreUid((await d.import()).uid, 'aa');
    d.lib.syncApplied();
    await d.sync();
    await d.on('a');
    // Read again since, as anything open.
    final open = documentVersion(d.score);
    await d.sync();
    expect(d.score.uid, 'aa');
    expect(d.score.id, before.id);
    expect(documentDate(d.score), shown);
    expect(documentVersion(d.score), open);
    expect(await DraftFolder.pagesOf(d.score.id).read(), {'of': 'pages'});
  });

  test('edited on both, the newer details win', () async {
    await d.on('a');
    final s = await imported(9);
    d.lib.update(s.copyWith(composer: 'Bach'));
    await d.sync();
    await d.on('b');
    final other = await imported(5);
    await Future<void>.delayed(const Duration(milliseconds: 5));
    d.lib.update(other.copyWith(composer: 'Handel'));
    await d.sync();
    expect(d.score.composer, 'Handel');
  });
}
