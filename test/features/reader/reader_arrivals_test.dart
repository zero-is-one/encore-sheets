import 'dart:io';

import 'package:encore_sheets/core/library/library.dart' show ArrivingScores;
import 'package:encore_sheets/core/models/score_section.dart';
import 'package:encore_sheets/core/sample_data/sample_library.dart';
import 'package:encore_sheets/core/storage/app_storage.dart';
import 'package:encore_sheets/core/storage/pending_files.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../ensemble/shared_helpers.dart';
import 'reader_turns_helpers.dart';

/// A setlist opened while a restore still downloads one of its PDFs.
void main() {
  late List<Score> scores;
  late File file;
  late Directory dir;

  Future<void> open(WidgetTester tester, {int slot = 0}) async {
    // Files on disk, but no database: its saves would never end on the
    // test's clock.
    dir = Directory.systemTemp.createTempSync('encore-arrivals-');
    await tester.runAsync(() => AppStorage.locate(dir: dir));
    Library.shared = Library.sample();
    scores = [addScore('Waltz'), addScore('Reel'), addScore('Jig')];
    file = AppStorage.file(scores[1].file!);
    file.deleteSync();
    Library.invalidateFiles();
    await tester.runAsync(() => Library.warmFiles(scores));
    PendingFiles.shared.replace([scores[1].file!]);
    openPdf(scores[0], FakePdf(2));
    openPdf(scores[2], FakePdf(2));
    Library.shared.saveSetlist(
      Setlist(
        id: 'turns',
        name: 'Turns',
        meta: '',
        scoreIds: [for (final s in scores) s.id],
      ),
    );
    await pumpReader(
      tester,
      scores,
      slot: slot,
      display: (o) => o
        ..twoUp = false
        ..halfTurns = false,
    );
  }

  Future<FakePdf> arrive(WidgetTester tester) async {
    file.writeAsBytesSync(pdfOf(5000, 9));
    ArrivingScores.arrived(scores[1].file!);
    final pdf = FakePdf(3);
    openPdf(scores[1], pdf);
    PendingFiles.shared.done(scores[1].file!);
    await settleReader(tester);
    return pdf;
  }

  Future<void> close(WidgetTester tester) async {
    await closeReader(tester);
    PendingFiles.shared.replace(const []);
    AppStorage.reset();
    Library.shared = Library.sample();
    dir.deleteSync(recursive: true);
  }

  Future<void> next(WidgetTester tester) async {
    await tester.sendKeyEvent(LogicalKeyboardKey.pageDown);
    await settleReader(tester);
  }

  testWidgets('a piece takes its place once its PDF is here', (tester) async {
    await open(tester);
    await next(tester);
    final view = readerView(tester);
    expect(view.page, 1);
    final pdf = await arrive(tester);
    // The reader stays as it was.
    expect(readerView(tester).document, view.document);
    expect(readerView(tester).page, 1);
    await next(tester);
    expect(readerView(tester).document, pdf);
    expect(Library.shared.activePosition, 2);
    await close(tester);
  });

  testWidgets('a piece given its missing PDF takes its place', (tester) async {
    await open(tester);
    // Missing, not on its way.
    PendingFiles.shared.replace(const []);
    await settleReader(tester);
    file.writeAsBytesSync(pdfOf(5000, 9));
    final pdf = FakePdf(3);
    // As File › Replace PDF does.
    Library.bumpRevision(scores[1].id);
    openPdf(scores[1], pdf);
    Library.shared.update(
      scores[1].copyWith(pages: 3).stamped([
        ScoreSection.document,
      ], DateTime.now()),
    );
    await settleReader(tester);
    await next(tester);
    await next(tester);
    expect(readerView(tester).document, pdf);
    expect(Library.shared.activePosition, 2);
    await close(tester);
  });

  testWidgets('opened on it: its place is kept, and the setlist goes on', (
    tester,
  ) async {
    await open(tester, slot: 1);
    expect(Library.shared.activePosition, 2);
    final pdf = await arrive(tester);
    expect(readerView(tester).document, pdf);
    for (var i = 0; i < 3; i++) {
      await next(tester);
    }
    expect(readerView(tester).document, isNot(pdf));
    expect(Library.shared.activePosition, 3);
    await close(tester);
  });
}
