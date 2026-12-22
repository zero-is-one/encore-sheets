import 'dart:io';

import 'package:encore_sheets/core/library/library.dart';
import 'package:encore_sheets/core/models/score.dart';
import 'package:encore_sheets/core/storage/app_storage.dart';
import 'package:encore_sheets/features/import/other_apps/forscore/fsb_source.dart';
import 'package:encore_sheets/features/import/other_apps/mobilesheets/msb_source.dart';
import 'package:encore_sheets/features/import/other_apps/other_app.dart';
import 'package:encore_sheets/features/reader/annotation/ink/ink_model.dart';
import 'package:encore_sheets/features/reader/annotation/stamps/stamps.dart';
import 'package:encore_sheets/features/reader/marks/score_marks.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:pdfrx/pdfrx.dart';

import 'bplist_writer.dart';
import 'fsb_fixture.dart';
import 'msb_fixture.dart';

/// A second import from another app, after pages of a songbook changed
/// here: the backup's page numbers no longer fit it.
void main() {
  late Directory dir;
  final lib = Library.shared;

  setUpAll(() async {
    await pdfrxInitialize();
    dir = await Directory.systemTemp.createTemp('changed_book');
    await AppStorage.init(dir: dir);
  });
  tearDownAll(() async {
    try {
      await dir.delete(recursive: true);
    } on FileSystemException {
      // Windows may hold a file open a moment longer.
    }
  });

  Score book(String title) =>
      lib.scores.firstWhere((s) => s.title == title && !s.isItem);

  /// The book loses its first page, and with it 'Song A' its place; 'Song
  /// B' moves up a page.
  void loseFirstPage(Score b) {
    lib.update(lib.byId(b.id).copyWith(pages: 5));
    final marks = ScoreMarks.of(b.id);
    marks.bookmarks.removeWhere((m) => m.title == 'Song A');
    marks.bookmarks.single
      ..start = 1
      ..end = 2;
    marks.changed();
  }

  Future<OtherAppResult> run(OtherAppBackup backup) async {
    final r = await backup.source!.run(
      OtherAppChoices(parts: OtherAppPart.values.toSet()),
      progress: (_) {},
      cancelled: () => false,
    );
    await backup.source!.dispose();
    return r;
  }

  List<(String, int?, int?)> pieces(Score b) => [
    for (final i in lib.itemsOf(lib.byId(b.id))) (i.title, i.from, i.to),
  ];

  test('forScore', () async {
    final path =
        await (FsbFixture()
              ..add(
                'A.4sb',
                writeBplist({
                  'Book.pdf|title': 'Forscore book',
                  'Book.pdf|bookmarks': [
                    {'Title': 'Song A', 'First Page': 1, 'Last Page': 2},
                    {'Title': 'Song B', 'First Page': 3, 'Last Page': 4},
                  ],
                }),
              )
              ..add(
                '{%DOCUMENTS_DIR%}/Book.pdf',
                await fixturePdf(6, label: 'fs'),
              ))
            .write(await dir.createTemp('fx'));
    Future<OtherAppResult> import() async =>
        run(await openForScoreBackup(path, name: 'x', temp: dir));

    expect((await import()).scores, 3);
    final b = book('Forscore book');
    expect(pieces(b), [('Song A', 0, 1), ('Song B', 2, 3)]);
    loseFirstPage(b);
    final again = await import();
    expect(pieces(b), [('Song B', 1, 2)]);
    expect((again.scores, again.duplicates), (0, 2));
    expect(again.notes[OtherAppNote.pagesDiffer], 1);
  });

  test('MobileSheets', () async {
    final f = MsbFixture(await dir.createTemp('fx'));
    final pdf = await fixturePdf(6, label: 'ms');
    final a = f.song('Song A');
    f.file(a, 'Book.pdf', bytes: pdf, pageOrder: '1-2');
    final b = f.song('Song B');
    f
      ..file(b, 'Book.pdf', pageOrder: '3-4')
      ..draw(f.mark(b, 0, 1, [1, 4, 2, 10, 10, 20, 20]));
    final path = f.write(name: 'changed.msb');
    Future<OtherAppResult> import() async =>
        run(await openMobileSheetsBackup(path, name: 'x', temp: dir));

    expect((await import()).scores, 2);
    final score = book('Book');
    expect(pieces(score), [('Song A', 0, 1), ('Song B', 2, 3)]);
    loseFirstPage(score);
    final song = lib.itemsOf(lib.byId(score.id)).single;
    ScoreInk.of(song.id).setPage(0, const []);
    final again = await import();
    expect(pieces(score), [('Song B', 1, 2)]);
    expect((again.scores, again.duplicates), (0, 1));
    // Song A, and Song B's drawing.
    expect(again.notes[OtherAppNote.pagesDiffer], 2);
    expect(ScoreInk.of(song.id).on(0), isEmpty);
  });

  test('MobileSheets: songs on the same pages, and custom stamps', () async {
    final f = MsbFixture(await dir.createTemp('fx'));
    final pdf = await fixturePdf(3, label: 'twins');
    final a = f.song('Twin A');
    f.file(a, 'Twins.pdf', bytes: pdf, pageOrder: '1-2');
    final b = f.song('Twin B');
    f
      ..file(b, 'Twins.pdf', pageOrder: '1-2')
      ..draw(f.mark(b, 0, 1, [1, 4, 2, 10, 10, 20, 20]))
      ..customStamp('smile.png', img.encodePng(img.Image(width: 4, height: 4)))
      ..stamp(f.mark(a, 0, 3, [10, 10]), file: 'stamps/smile.png');
    final path = f.write(name: 'twins.msb');
    Future<OtherAppResult> import() async =>
        run(await openMobileSheetsBackup(path, name: 'x', temp: dir));

    await import();
    final score = book('Twins');
    expect(
      pieces(score),
      unorderedEquals([('Twin A', 0, 1), ('Twin B', 0, 1)]),
    );
    List<int> marks() => [
      for (final i in lib.itemsOf(lib.byId(score.id)))
        ScoreInk.of(i.id).on(0).length,
    ];
    expect(marks(), [1, 1]);
    final stamps = CustomStamps.shared.items.length;
    expect(stamps, 1);
    await import();
    expect(
      pieces(score),
      unorderedEquals([('Twin A', 0, 1), ('Twin B', 0, 1)]),
    );
    expect(marks(), [1, 1]);
    expect(CustomStamps.shared.items.length, stamps);
  });
}
