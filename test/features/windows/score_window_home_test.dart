import 'dart:async';
import 'dart:io';

import 'package:encore_sheets/core/library/library.dart';
import 'package:encore_sheets/core/library/library_import.dart';
import 'package:encore_sheets/core/models/score.dart';
import 'package:encore_sheets/core/models/setlist.dart';
import 'package:encore_sheets/core/storage/app_storage.dart';
import 'package:encore_sheets/features/reader/reader_screen.dart';
import 'package:encore_sheets/features/windows/score_window_home.dart';
import 'package:encore_sheets/features/windows/score_windows.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pdfrx/pdfrx.dart';

import '../../helpers/localized_app.dart';

void main() {
  testWidgets("a setlist's window starts at the first piece that opens", (
    tester,
  ) async {
    GoogleFonts.config.allowRuntimeFetching = false;
    // Popovers are built ahead when idle; waiting for that, the test's
    // clock would never move on.
    final strategy = tester.binding.schedulingStrategy;
    tester.binding.schedulingStrategy = ({
      required priority,
      required scheduler,
    }) => true;
    addTearDown(() => tester.binding.schedulingStrategy = strategy);
    late Directory dir;
    late Score here;
    late String uid;
    await tester.runAsync(() async {
      await pdfrxInitialize();
      dir = await Directory.systemTemp.createTemp('window-home-');
      await AppStorage.init(dir: dir);
      await Library.load();
      final library = Library.shared;
      final pdf = File('assets/test_scores/minuet_in_g.pdf').readAsBytesSync();
      final gone = await library.importPdf(pdf, fileName: 'Gone.pdf');
      here = await library.importPdf(pdf, fileName: 'Here.pdf');
      AppStorage.file(gone.file!).deleteSync();
      Library.invalidateFiles();
      library.saveSetlist(
        Setlist(
          id: 'w',
          name: 'W',
          meta: '',
          uid: 'set-w',
          scoreIds: [gone.id, here.id],
        ),
      );
      uid = library.setlistById('w')!.uid;
    });
    await tester.pumpWidget(
      LocalizedApp(home: ScoreWindowHome(uid: '$setlistWindowPrefix$uid')),
    );
    for (
      var i = 0;
      i < 100 && find.byType(CircularProgressIndicator).evaluate().isNotEmpty;
      i++
    ) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pump();
      if (find.byType(ReaderScreen).evaluate().isNotEmpty) break;
    }
    expect(find.byType(ScoreWindowPicker), findsNothing);
    final reader = tester.widget<ReaderScreen>(find.byType(ReaderScreen));
    expect((reader.score.id, reader.setlistSlot), (here.id, 1));
    expect(reader.page, 0);

    // Left on that piece's second page, it comes back there.
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(
      LocalizedApp(home: ScoreWindowHome(uid: 'set:1:$uid', page: 1)),
    );
    for (
      var i = 0;
      i < 100 && find.byType(ReaderScreen).evaluate().isEmpty;
      i++
    ) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pump();
    }
    final back = tester.widget<ReaderScreen>(find.byType(ReaderScreen));
    expect((back.score.id, back.setlistSlot, back.page), (here.id, 1, 1));

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
    // The reader saved on the test's clock: it runs on until that's done.
    var closed = false;
    unawaited(
      AppStorage.flush()
          .then((_) => Library.close())
          .then((_) => closed = true),
    );
    for (var i = 0; i < 100 && !closed; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump();
    }
    AppStorage.reset();
    await tester.runAsync(() async {
      try {
        await dir.delete(recursive: true);
      } on FileSystemException {
        // A PDF still open: the system clears it.
      }
    });
  });
}
