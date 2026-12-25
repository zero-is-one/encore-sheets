import 'dart:io';

import 'package:encore_sheets/core/library/pdf_sources.dart';
import 'package:encore_sheets/core/sample_data/sample_library.dart';
import 'package:encore_sheets/core/storage/app_storage.dart';
import 'package:encore_sheets/features/reader/marks/score_marks.dart';
import 'package:encore_sheets/features/reader/score_details/file/details_file.dart';
import 'package:encore_sheets/features/reader/score_details/file/replace_pdf.dart';
import 'package:encore_sheets/features/reader/score_details/score_details_card.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../../../helpers/localized_app.dart';
import '../../ensemble/shared_helpers.dart';

/// Replacing a PDF that's missing from the library folder: there's no
/// earlier version to keep the markings left out.
void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  for (final (marked, toast) in [
    (
      true,
      'PDF replaced. Markings with no page in the new file were deleted for '
          'good.',
    ),
    (false, 'PDF replaced.'),
  ]) {
    testWidgets('the old PDF missing, it promises no earlier version, '
        '${marked ? 'with' : 'without'} markings left out', (tester) async {
      // Where pdfrx caches, asked for as it starts.
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('plugins.flutter.io/path_provider'),
        (_) async => Directory.systemTemp.path,
      );
      final dir = Directory.systemTemp.createTempSync('encore-replace-');
      await tester.runAsync(() => AppStorage.locate(dir: dir));
      Library.shared = Library.sample();
      ScoreMarks.clearCache();
      final score = addScore('Waltz', pages: 2);
      if (marked) {
        ScoreMarks.of(score.id)
          ..bookmarks.add(
            Bookmark(title: 'Coda', start: 1, color: const Color(0xFFF5B841)),
          )
          ..changed();
      }
      AppStorage.file(score.file!).deleteSync();
      Library.invalidateFiles();
      await tester.runAsync(() => Library.warmFiles([score]));
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        LocalizedApp(
          home: Scaffold(
            body: ScoreDetailsCard(
              score: score,
              onClose: () {},
              onNewTab: () {},
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.text('File'));
      await tester.pump(const Duration(milliseconds: 300));
      tester
          .widget<DetailsFile>(find.byType(DetailsFile))
          .onReplace(
            NewPdf(
              bytes: Uint8List(3),
              pages: 1,
              source: const PdfSource.file('minuet_urtext.pdf'),
            ),
          );
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.textContaining('earlier version'), findsNothing);
      expect(
        find.text(
          '1 page with markings has no page in the new file. Its markings '
          'will be deleted for good.',
        ),
        marked ? findsOneWidget : findsNothing,
      );
      await tester.tap(find.text('Replace'));
      // The file is written as both clocks go on.
      Future<void> work() async {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 10)),
        );
        await tester.pump(const Duration(milliseconds: 10));
      }

      for (var i = 0; i < 500 && find.text(toast).evaluate().isEmpty; i++) {
        await work();
      }
      expect(find.text(toast), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 10));
      for (var i = 0; i < 30; i++) {
        await work();
      }
      AppStorage.reset();
      ScoreMarks.clearCache();
      Library.shared = Library.sample();
      dir.deleteSync(recursive: true);
    });
  }
}
