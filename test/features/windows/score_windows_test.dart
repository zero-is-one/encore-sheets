import 'dart:convert';
import 'dart:io';

import 'package:encore_sheets/core/library/library.dart';
import 'package:encore_sheets/core/models/score.dart';
import 'package:encore_sheets/core/models/score_section.dart';
import 'package:encore_sheets/core/storage/app_storage.dart';
import 'package:encore_sheets/core/window_mode.dart';
import 'package:encore_sheets/features/reader/practice/practice_tools.dart';
import 'package:encore_sheets/features/reader/widgets/reader_tools.dart';
import 'package:encore_sheets/features/windows/score_window_host.dart';
import 'package:encore_sheets/features/windows/score_windows.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  _releaseOffScreen();

  group('opening a window', () {
    final score = Library.sample().scores.first;

    test('passes the uid, title and page', () {
      expect(scoreWindowRequest(score, page: 4), {
        'uid': score.uid,
        'title': score.title,
        'page': '4',
      });
    });

    test('no page means where the score was left', () {
      expect(scoreWindowRequest(score)['page'], '');
      expect(scoreWindowRequest(score, page: -1)['page'], '');
    });

    test('is not offered where the platform has no score windows', () {
      expect(ScoreWindows().canOpen(score), isFalse);
    });

    test('a setlist passes its marked uid and name', () {
      final setlist = Library.sample().setlists.first.copyWith(uid: 'set-9');
      expect(setlistWindowRequest(setlist), {
        'uid': 'set:set-9',
        'title': setlist.name,
        'page': '',
      });
      // Still within what the native sides accept for a uid.
      expect(
        RegExp(r'^[A-Za-z0-9._:-]{1,128}$')
            .hasMatch(setlistWindowRequest(setlist)['uid']!),
        isTrue,
      );
      expect(ScoreWindows().canOpenSetlist(setlist), isFalse);
    });
  });

  test('a setlist window keeps the slot it is at', () {
    final l = Library.sample().setlists.first.copyWith(uid: 'set-9');
    expect(setlistWindowUid(l, slot: 4), 'set:4:set-9');
    expect(parseSetlistWindowUid('set:4:set-9'), (uid: 'set-9', slot: 4));
    // As saved before, and one never opened.
    expect(parseSetlistWindowUid('set:set-9'), (uid: 'set-9', slot: null));
    expect(parseSetlistWindowUid('abc-1'), isNull);
  });

  group('a window starts from its arguments', () {
    test('score and page', () {
      expect(parseScoreWindowArgs(['abc-1', '3']), (uid: 'abc-1', page: 3));
    });

    test('no score: the score list', () {
      expect(parseScoreWindowArgs(const []), (uid: null, page: null));
      expect(parseScoreWindowArgs(['', '']), (uid: null, page: null));
    });

    test('a page that is not a page is where the score was left', () {
      expect(parseScoreWindowArgs(['a', 'x']).page, isNull);
      expect(parseScoreWindowArgs(['a', '-2']).page, isNull);
    });
  });

  group('a score window only reads', () {
    late Directory dir;

    setUp(() async {
      dir = await Directory.systemTemp.createTemp('score_window_test');
      await AppStorage.init(dir: dir);
    });

    tearDown(() async {
      AppStorage.reset();
      WindowMode.scoreWindow = false;
      await dir.delete(recursive: true);
    });

    test('its saves and deletes are dropped', () async {
      AppStorage.write('prefs', {'n': 1});
      await AppStorage.flush();
      AppStorage.readOnly = true;
      AppStorage.write('prefs', {'n': 2});
      AppStorage.write('other', {'n': 3});
      AppStorage.remove('prefs');
      await AppStorage.flush();
      expect(AppStorage.read('prefs'), {'n': 1});
      expect(AppStorage.read('other'), isNull);
    });

    test('it takes the library the main app saved, without saving', () {
      AppStorage.readOnly = true;
      final mine = Library.fromJson(Library.sample().toJson());
      final saved = Library.sample();
      final first = saved.scores.first;
      saved.update(first.copyWith(annotated: !first.annotated));
      var rebuilt = 0;
      mine
        ..addListener(() => rebuilt++)
        ..adopt(Library.fromJson(saved.toJson()));
      expect(mine.scores.first.annotated, saved.scores.first.annotated);
      expect(rebuilt, 1);
      expect(AppStorage.read('library'), isNull);
    });

    test('a page edit there opens the PDF again, and nothing else does', () {
      AppStorage.readOnly = true;
      final saved = Library.sample();
      final [book, other, ...] = saved.scores;
      final piece = Score(
        id: 9001,
        title: 'Piece',
        parent: book.uid,
        from: 1,
        to: 2,
      );
      saved.add(piece);
      Library copy() => Library.fromJson(saved.toJson());
      final mine = Library.shared = copy();
      addTearDown(() => Library.shared = Library.sample());
      List<DocumentVersion> versions() => [
        for (final id in [book.id, piece.id, other.id])
          documentVersion(mine.byId(id)),
      ];

      final before = versions();
      mine.adopt(copy());
      saved.update(saved.byId(book.id).copyWith(title: 'Renamed'));
      mine.adopt(copy());
      expect(mine.byId(book.id).title, 'Renamed');
      expect(versions(), before);

      final edited = DateTime.now().add(const Duration(minutes: 1));
      saved.update(
        saved.byId(book.id).stamped([ScoreSection.document], edited),
      );
      mine.adopt(copy());
      final after = versions();
      expect(after[0], isNot(before[0]));
      expect(after[1], isNot(before[1]), reason: 'it shows its pages');
      expect(after[2], before[2]);
      mine.adopt(copy());
      expect(versions(), after);
    });

    testWidgets('it takes the audio the main app added and renamed', (
      tester,
    ) async {
      final f = AppStorage.file('audio/library.json')
        ..parent.createSync(recursive: true);
      // As the main app saves it.
      void save(List<String> names) => f.writeAsStringSync(
        jsonEncode({
          'items': [
            for (final (i, name) in names.indexed)
              {
                'id': '$i',
                'name': name,
                'file': 'audio/library/$i.mp3',
                'ms': 1000,
                'scores': [7],
              },
          ],
        }),
      );
      save(['Track']);
      AppStorage.readOnly = true;
      final open = PracticeTools(scoreId: 7);
      ScoreWindowHost.start();
      List<String> on(PracticeTools t) => [
        for (final s in t.audio.sources) s.name,
      ];
      expect(on(open), ['Track']);
      save(['Slower', 'Second']);
      await tester.pump(const Duration(seconds: 3));
      expect(on(open), ['Slower', 'Second']);
      final next = PracticeTools(scoreId: 7);
      expect(on(next), ['Slower', 'Second']);
      ScoreWindowHost.stop();
      next.dispose();
      open.dispose();
    });

    testWidgets('it keeps a synced track the main app never opened', (
      tester,
    ) async {
      final f = AppStorage.file('audio/library.json')
        ..parent.createSync(recursive: true);
      const file = 'audio/7/track.mp3';
      // As the main app saves it.
      Map<String, Object?> item(String id, String file, List<int> scores) => {
        'id': id,
        'name': id,
        'file': file,
        'ms': 60000,
        'scores': scores,
      };
      Future<void> save(List<Object?> items) async {
        f.writeAsStringSync(jsonEncode({'items': items}));
        await tester.pump(const Duration(seconds: 3));
      }

      void track(String? path) {
        AppStorage.readOnly = false;
        AppStorage.write('practice/7', {
          if (path != null)
            'track': {
              'path': path,
              'name': 'Track',
              'ms': 60000,
              'cues': [
                {'page': 2, 'ms': 500},
              ],
            },
        });
        AppStorage.readOnly = true;
      }

      track(file);
      f.writeAsStringSync(jsonEncode({'items': <Object?>[]}));
      final t = PracticeTools(scoreId: 7);
      ScoreWindowHost.start();
      addTearDown(ScoreWindowHost.stop);
      final a = t.audio;
      void plays() {
        expect([for (final s in a.sources) s.path], [endsWith(file)]);
        expect([for (final s in a.playing) s.path], [endsWith(file)]);
        expect(a.cuesFor(a.current!.key).single.page, 2);
        expect(t.track.playing, isTrue);
      }

      t.track.play();
      final other = item('other', 'audio/library/o.mp3', [8]);
      await save([other]);
      plays();
      // Again, and once the main app has opened the score as well.
      await save([
        {...other, 'name': 'Renamed'},
      ]);
      plays();
      await save([
        other,
        item('theirs', file, [7]),
      ]);
      plays();
      expect(a.current!.key, 'lib:theirs');
      // Taken off there.
      await save([other, item('theirs', file, [])]);
      expect(a.sources, isEmpty);
      t.dispose();

      // Or replaced before it was opened there.
      final again = PracticeTools(scoreId: 7);
      expect(again.audio.sources, hasLength(1));
      track(null);
      await save([
        other,
        item('theirs', file, [9]),
      ]);
      expect(again.audio.sources, isEmpty);
      again.dispose();
    });

    test('it leaves out the tools that edit', () {
      WindowMode.scoreWindow = true;
      expect(ReaderTool.display.available, isTrue);
      expect(ReaderTool.find.available, isTrue);
      expect(ReaderTool.annotate.available, isFalse);
      expect(ReaderTool.crop.available, isFalse);
      expect(ReaderTool.trash.available, isFalse);
      expect(ReaderTool.sync.available, isFalse);
      WindowMode.scoreWindow = false;
      expect(ReaderTool.values.every((t) => t.available), isTrue);
    });
  });
}

/// Closing a window that's off the screen, which gets no frames.
void _releaseOffScreen() {
  testWidgets('a hidden window lets go too', (tester) async {
    await tester.pumpWidget(const SizedBox());
    for (final s in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(s);
    }
    expect(tester.binding.framesEnabled, isFalse);
    var done = false;
    final release = ScoreWindowHost.release().then((_) => done = true);
    await tester.pump(const Duration(seconds: 2));
    await tester.pump(const Duration(seconds: 2));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 200)),
    );
    await tester.pump(const Duration(seconds: 1));
    expect(done, isTrue);
    await release;
    for (final s in [
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(s);
    }
    ScoreWindowHost.released.value = false;
  });
}
