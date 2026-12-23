import 'dart:io';

import 'package:encore_sheets/core/library/library.dart';
import 'package:encore_sheets/core/library/library_import.dart';
import 'package:encore_sheets/core/library/pdf_pages.dart';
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

  /// [s]'s last page comes first, and its pieces move down one: as many
  /// pages as before, in another order.
  Future<void> moveLastPage(Score s) async {
    final now = lib.byId(s.id);
    final pdf = await assemblePdf(now, [
      for (final p in [now.pages, for (var i = 1; i < now.pages; i++) i])
        (source: 'self', page: p, quarterTurns: 0),
    ]);
    await lib.replacePdf(now, pdf);
    final marks = ScoreMarks.of(s.id);
    for (final m in marks.bookmarks) {
      m.start += 1;
      if (m.end case final end?) m.end = end + 1;
    }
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

  test('forScore: pages moved', () async {
    final path =
        await (FsbFixture()
              ..add(
                'A.4sb',
                writeBplist({
                  'Moved.pdf|title': 'Moved book',
                  'Moved.pdf|bookmarks': [
                    {'Title': 'Song A', 'First Page': 1, 'Last Page': 2},
                    {'Title': 'Coda', 'First Page': 5, 'Last Page': 5},
                  ],
                }),
              )
              ..add(
                '{%DOCUMENTS_DIR%}/Moved.pdf',
                await fixturePdf(6, label: 'moved'),
              ))
            .write(await dir.createTemp('fx'));
    Future<OtherAppResult> import() async =>
        run(await openForScoreBackup(path, name: 'x', temp: dir));

    await import();
    final b = book('Moved book');
    expect(pieces(b), [('Song A', 0, 1)]);
    await moveLastPage(b);
    final had = [for (final m in ScoreMarks.of(b.id).bookmarks) m.start];
    final again = await import();
    expect(pieces(b), [('Song A', 1, 2)]);
    expect((again.scores, again.duplicates), (0, 2));
    expect([for (final m in ScoreMarks.of(b.id).bookmarks) m.start], had);
  });

  test('MobileSheets: pages moved', () async {
    final f = MsbFixture(await dir.createTemp('fx'));
    void draw(int song) =>
        f.draw(f.mark(song, 0, 1, [1, 4, 2, 10, 10, 20, 20]));
    final a = f.song('Moved A');
    f.file(
      a,
      'Order.pdf',
      bytes: await fixturePdf(6, label: 'order'),
      pageOrder: '1-2',
    );
    draw(a);
    f.file(f.song('Moved B'), 'Order.pdf', pageOrder: '3-4');
    // A PDF of its own, and one put together.
    final whole = f.song('Whole');
    f.file(whole, 'Whole.pdf', bytes: await fixturePdf(2, label: 'whole'));
    draw(whole);
    final built = f.song('Built');
    f.file(
      built,
      'Built.pdf',
      bytes: await fixturePdf(3, label: 'built'),
      pageOrder: '2,1',
    );
    draw(built);
    final path = f.write(name: 'moved.msb');
    Future<OtherAppResult> import() async =>
        run(await openMobileSheetsBackup(path, name: 'x', temp: dir));
    int inkOn(Score s) =>
        ScoreInk.of(s.id).on(0).length + ScoreInk.of(s.id).on(1).length;

    expect((await import()).scores, 4);
    final order = book('Order');
    // Not changed, nothing is left out.
    expect((await import()).notes[OtherAppNote.pagesDiffer], isNull);
    final scores = [
      lib.itemsOf(order).firstWhere((s) => s.title == 'Moved A'),
      book('Whole'),
      book('Built'),
    ];
    expect(scores.map(inkOn), [1, 1, 1]);
    for (final s in scores) {
      ScoreInk.of(s.id).setPage(0, const []);
    }
    for (final s in [order, ...scores.skip(1)]) {
      await moveLastPage(s);
    }
    final again = await import();
    expect(pieces(order), [('Moved A', 1, 2), ('Moved B', 3, 4)]);
    expect((again.scores, again.duplicates), (0, 4));
    expect(again.notes[OtherAppNote.pagesDiffer], 3);
    expect(scores.map(inkOn), [0, 0, 0]);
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

  test('MobileSheets: pages moved in a PDF put together before its '
      'fingerprint was kept', () async {
    final f = MsbFixture(await dir.createTemp('fx'));
    final song = f.song('Early');
    f
      ..file(
        song,
        'Early.pdf',
        bytes: await fixturePdf(3, label: 'early'),
        pageOrder: '2,1',
      )
      ..draw(f.mark(song, 0, 1, [1, 4, 2, 10, 10, 20, 20]));
    final path = f.write(name: 'early.msb');
    Future<OtherAppResult> import() async {
      final r = await run(
        await openMobileSheetsBackup(path, name: 'x', temp: dir),
      );
      AppStorage.write(
        'import-sources',
        {...AppStorage.read('import-sources')!}
          ..removeWhere((k, _) => k.endsWith(' pdf')),
      );
      return r;
    }

    await import();
    expect((await import()).notes[OtherAppNote.pagesDiffer], isNull);
    final s = book('Early');
    ScoreInk.of(s.id).setPage(0, const []);
    await Future<void>.delayed(const Duration(milliseconds: 1100));
    await moveLastPage(s);
    expect((await import()).notes[OtherAppNote.pagesDiffer], 1);
    expect(ScoreInk.of(s.id).on(0), isEmpty);
  });

  test('MobileSheets: drawings stay off pages that move after the import '
      'looked, or that it could not look at', () async {
    final f = MsbFixture(await dir.createTemp('fx'));
    final song = f.song('Late');
    f
      ..file(
        song,
        'Late.pdf',
        bytes: await fixturePdf(3, label: 'late'),
        pageOrder: '2,1',
      )
      ..draw(f.mark(song, 0, 1, [1, 4, 2, 10, 10, 20, 20]));
    final path = f.write(name: 'late.msb');
    Future<OtherAppBackup> open() =>
        openMobileSheetsBackup(path, name: 'x', temp: dir);
    await run(await open());
    final s = book('Late');
    ScoreInk.of(s.id).setPage(0, const []);
    final before = await open();
    await moveLastPage(s);
    expect((await run(before)).notes[OtherAppNote.pagesDiffer], 1);
    expect(ScoreInk.of(s.id).on(0), isEmpty);

    // Its PDF can't be read as the import looks.
    final pdf = AppStorage.file(lib.byId(s.id).file!);
    final away = pdf.renameSync('${pdf.path}.away');
    final unseen = await open();
    away.renameSync(pdf.path);
    expect((await run(unseen)).notes[OtherAppNote.pagesDiffer], 1);
    expect(ScoreInk.of(s.id).on(0), isEmpty);
  });
}
