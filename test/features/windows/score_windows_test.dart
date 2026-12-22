import 'dart:io';

import 'package:encore_sheets/core/library/library.dart';
import 'package:encore_sheets/core/models/score.dart';
import 'package:encore_sheets/core/models/score_section.dart';
import 'package:encore_sheets/core/storage/app_storage.dart';
import 'package:encore_sheets/core/window_mode.dart';
import 'package:encore_sheets/features/reader/widgets/reader_tools.dart';
import 'package:encore_sheets/features/windows/score_window_host.dart';
import 'package:encore_sheets/features/windows/score_windows.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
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
