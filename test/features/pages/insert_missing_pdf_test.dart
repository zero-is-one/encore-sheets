import 'dart:io';

import 'package:encore_sheets/core/library/library.dart';
import 'package:encore_sheets/core/library/library_import.dart';
import 'package:encore_sheets/core/models/score.dart';
import 'package:encore_sheets/core/storage/app_storage.dart';
import 'package:encore_sheets/core/storage/draft_folder.dart';
import 'package:encore_sheets/features/pages/page_editor_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pdfrx/pdfrx.dart';

import '../../helpers/localized_app.dart';
import '../import/msb_fixture.dart';

/// Insert › From another score, when that score's PDF isn't there: its
/// pages could never be saved.
void main() {
  late Directory dir;
  late Score open, other;

  setUpAll(() async {
    GoogleFonts.config.allowRuntimeFetching = false;
    await pdfrxInitialize();
  });

  Future<void> start(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1200, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.runAsync(() async {
      dir = await Directory.systemTemp.createTemp('encore-insert-');
      await AppStorage.init(dir: dir);
      await Library.load();
      open = await Library.shared.importPdf(
        await fixturePdf(2),
        fileName: 'Open.pdf',
      );
      other = await Library.shared.importPdf(
        await fixturePdf(3),
        fileName: 'Other.pdf',
      );
    });
    // In the test's own time.
    DraftFolder.reset();
    await tester.pumpWidget(
      LocalizedApp(
        home: Scaffold(
          body: PageEditorBody(
            score: open,
            pageCount: 2,
            thumb: (context, page) => Text('pdf $page'),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> finish(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 8));
    await tester.runAsync(() async {
      await AppStorage.flush();
      await Library.close();
      AppStorage.reset();
      await dir.delete(recursive: true);
    });
  }

  void lose(Score s) {
    File(Library.pathOf(s)!).deleteSync();
    Library.invalidateFiles();
  }

  Future<void> insertOther(WidgetTester tester) async {
    await tester.tap(find.text('Insert pages').first);
    await tester.pump();
    await tester.tap(find.text('From another score…'));
    await tester.pump();
    await tester.tap(find.text('Other'));
    await tester.pumpAndSettle();
  }

  testWidgets('is refused', (tester) async {
    await start(tester);
    lose(other);
    await insertOther(tester);
    expect(find.text('The PDF of “Other” is missing'), findsOneWidget);
    expect(find.text('Other p.1'), findsNothing);
    await finish(tester);
  });

  testWidgets('is named when it went after they were inserted', (tester) async {
    await start(tester);
    await insertOther(tester);
    expect(find.text('Other p.1'), findsOneWidget);
    lose(other);
    await tester.runAsync(() async {
      await tester.tap(find.text('Done'));
      await Future<void>.delayed(const Duration(seconds: 1));
    });
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(
      find.textContaining('The PDF of “Other” is missing'),
      findsOneWidget,
    );
    expect(find.byType(PageEditorBody), findsOneWidget);
    await finish(tester);
  });
}
