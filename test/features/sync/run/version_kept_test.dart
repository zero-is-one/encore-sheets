import 'dart:io';

import 'package:encore_sheets/core/library/earlier_versions.dart';
import 'package:encore_sheets/core/library/library.dart';
import 'package:encore_sheets/core/models/score.dart';
import 'package:encore_sheets/core/storage/app_storage.dart';
import 'package:encore_sheets/features/reader/marks/button_score.dart';
import 'package:encore_sheets/features/reader/marks/score_marks.dart';
import 'package:encore_sheets/features/reader/practice/practice_store.dart';
import 'package:encore_sheets/features/reader/practice/practice_tools.dart';
import 'package:encore_sheets/features/sync/model/sync_options.dart';
import 'package:flutter_test/flutter_test.dart';

import 'devices.dart';

/// The earlier version a synced page change keeps.
void main() {
  late Devices d;
  setUp(() => d = Devices());
  tearDown(() => d.close());

  Map<String, Object?> ink(int page) => {
    '$page': [
      {
        'k': 'pen',
        'l': 0,
        'c': 4278190080,
        'w': 2.0,
        'p': [0.1, 0.1, 0.2, 0.2],
      },
    ],
  };

  test(
    'is kept, too, of a PDF that has another name since a restore',
    () async {
      await d.on('a');
      await d.import();
      await d.sync();
      await d.on('b');
      await d.sync();
      final s = d.score;
      final renamed = s.copyWith(file: 'scores/${s.id}-x1.pdf');
      d.pdfOf(s).renameSync(AppStorage.file(renamed.file!).path);
      d.lib
        ..putSyncedScore(renamed)
        ..syncApplied();

      await d.on('a');
      await d.repage(d.score, Devices.music(200));
      await d.sync();
      await d.on('b');
      await d.sync();
      expect(d.pdfOf(d.score).readAsBytesSync(), Devices.music(200));
      final kept = EarlierVersions.shared.all.single;
      expect((await EarlierVersions.shared.read(kept)).pdf, Devices.music(251));
      // Nothing is left of the old one.
      expect(
        Directory(AppStorage.file('scores').path).listSync(),
        hasLength(1),
      );
    },
  );

  test('has the page turns of takes, which are gone with their '
      'page', () async {
    List<Object?> turns(int page) => [
      {'page': page, 'ms': 1000},
    ];
    await d.on('a');
    final book = await d.import();
    final piece = d.lib.addItem(book, title: 'A piece', from: 0, to: 1);
    final track = {'path': 'audio/library/t.m4a', 'name': 't', 'ms': 9000};
    AppStorage.file('audio/library/t.m4a')
      ..createSync(recursive: true)
      ..writeAsBytesSync([1, 2, 3]);
    AppStorage.write('practice/${book.id}', {
      'track': {...track, 'cues': turns(2)},
    });
    await AppStorage.flush();
    await d.sync();
    for (final open in [false, true]) {
      await d.on('b');
      await d.sync();
      final here = d.lib.scoreByUid(book.uid)!;
      Map<String, Object?> doc(Score s) => AppStorage.read('practice/${s.id}')!;
      final tools = open ? PracticeTools(scoreId: here.id) : null;
      const take = 'take:audio/1/take_1.m4a';
      for (final s in [here, d.lib.scoreByUid(piece.uid)!]) {
        AppStorage.write('practice/${s.id}', {
          ...?AppStorage.read('practice/${s.id}'),
          'cues': {take: turns(3), 'lib:other': turns(3)},
        });
      }
      tools?.audio.setCues({...tools.audio.cueMap, 'lib:other': []});
      tools?.audio.cueMap[take] = PracticeStore.cuesFromJson(turns(3));
      await d.sync();
      expect(doc(here)['cues'], contains(take));

      // Its pages change, and with them the turns of its track.
      await d.on('a');
      final (page, music) = open ? (3, 101) : (1, 200);
      AppStorage.write('practice/${book.id}', {
        'track': {...track, 'cues': turns(page)},
      });
      await d.repage(
        d.lib.byId(book.id),
        Devices.music(music),
        order: [0, 1, null],
      );
      await d.sync();
      await d.on('b');
      await d.sync();
      final now = doc(here);
      expect((now['track']! as Map)['cues'], turns(page));
      expect(now['cues'], anyOf(isNull, isNot(contains(take))));
      expect(now['cues'], anyOf(isNull, isNot(contains('lib:other'))));
      expect(doc(d.lib.scoreByUid(piece.uid)!)['cues'], isEmpty);
      if (tools != null) {
        expect(tools.audio.cueMap[take], anyOf(isNull, isEmpty));
        final key = tools.audio.current!.key;
        expect(tools.audio.cuesFor(key).single.page, page);
      }
      final kept = await EarlierVersions.shared.read(
        EarlierVersions.shared.all.first,
      );
      expect((kept.marks['audioCues']! as Map)[take], turns(3));
      tools?.dispose();
    }
  });

  test('holds its pieces and the buttons that open it as they were, '
      'whatever their titles', () async {
    await d.on('a');
    final book = await d.import();
    final piece = d.lib.addItem(book, title: 'A piece', from: 0, to: 1);
    AppStorage.write('ink/${piece.id}', ink(0));
    // This one's change comes first.
    final other = await d.import(101);
    d.lib.update(other.copyWith(title: 'Another'));
    ScoreMarks.of(other.id)
      ..buttons.add(
        PageButton(
          page: 0,
          at: const Offset(.5, .5),
          label: 'Book',
          action: ButtonAction.openScore,
          value: formatScoreAt(book.uid, 0),
        ),
      )
      ..changed();
    await d.sync();
    await d.on('b');
    await d.sync();
    expect(EarlierVersions.shared.all, isEmpty);

    // The first page goes last.
    await d.on('a');
    await d.repage(d.lib.byId(book.id), Devices.music(200));
    AppStorage.write('ink/${piece.id}', ink(1));
    ScoreMarks.of(other.id)
      ..buttons.single.value = formatScoreAt(book.uid, 2)
      ..changed();
    await d.repage(d.lib.byId(other.id), Devices.music(100));
    await d.sync();
    await d.on('b');
    await d.sync();

    final kept = EarlierVersions.shared.all.firstWhere(
      (v) => v.uid == book.uid,
    );
    final marks = (await EarlierVersions.shared.read(kept)).marks;
    final was = (marks['pieces']! as Map)[piece.uid]! as Map;
    final pages = (was['ink']! as Map).keys;
    expect(pages.where((k) => int.tryParse('$k') != null), ['0']);
    final button = (marks['openers']! as List).single as Map;
    expect((button['button'] as Map)['value'], formatScoreAt(book.uid, 0));
  });

  group('page turns learnt here', () {
    const take = 'take:audio/1/take_1.m4a';
    List<Object?> turns() => [
      {'page': 3, 'ms': 1000},
    ];
    Map<String, Object?>? doc() => AppStorage.read('practice/${d.score.id}');

    /// Device b with the score of a, and turns; then [change]d on a.
    Future<void> learnt(
      Map<String, Object?> practice,
      Future<void> Function() change, {
      SyncOptions? options,
      bool missing = false,
    }) async {
      await d.on('a');
      await d.import();
      await d.sync(options: options);
      await d.on('b');
      await d.sync(options: options);
      AppStorage.file('audio/library/t.m4a')
        ..createSync(recursive: true)
        ..writeAsBytesSync([1, 2, 3]);
      AppStorage.write('practice/${d.score.id}', practice);
      if (missing) d.pdfOf(d.score).deleteSync();
      await d.on('a');
      await change();
      await d.sync(options: options);
      await d.on('b');
      await d.sync(options: options);
      expect(d.pdfOf(d.score).existsSync(), isTrue);
    }

    Future<void> repage() =>
        d.repage(d.score, Devices.music(200), order: [null]);

    test('go with the pages of a PDF that was missing', () async {
      await learnt(
        {
          'cues': {take: turns()},
        },
        repage,
        missing: true,
      );
      expect(d.score.pages, 1);
      expect(doc()?['cues'], anyOf(isNull, isEmpty));
    });

    test('stay when it comes back with the same pages', () async {
      await learnt(
        {
          'cues': {take: turns()},
        },
        () async {},
        missing: true,
      );
      expect((doc()!['cues']! as Map)[take], turns());
    });

    test('go from its track too when tracks are left out', () async {
      await learnt(
        {
          'track': {
            'path': 'audio/library/t.m4a',
            'name': 't',
            'ms': 9000,
            'cues': turns(),
          },
        },
        repage,
        options: Devices.usual.copyWith(audio: false),
      );
      final track = doc()!['track']! as Map;
      expect(track['name'], 't');
      expect(track['cues'], anyOf(isNull, isEmpty));
    });
  });
}
