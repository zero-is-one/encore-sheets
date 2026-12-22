import 'dart:typed_data';

import 'package:encore_sheets/core/library/earlier_versions.dart';
import 'package:encore_sheets/core/library/pdf_sources.dart';
import 'package:encore_sheets/core/sample_data/sample_library.dart';
import 'package:encore_sheets/features/reader/score_details/file/file_tab_actions.dart';
import 'package:encore_sheets/features/reader/score_details/file/replace_pdf.dart';
import 'package:encore_sheets/features/reader/score_details/file/replace_pdf_view.dart';
import 'package:encore_sheets/features/reader/score_details/score_details_card.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../../../helpers/localized_app.dart';

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);
  tearDown(() {
    EarlierVersions.shared.clear();
    PdfSources.shared.load();
  });

  final asked = <String>[];

  Future<void> pump(WidgetTester tester, Size size, Widget child) async {
    asked.clear();
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(LocalizedApp(home: Scaffold(body: child)));
    await tester.pump(const Duration(milliseconds: 300));
  }

  Widget card(Score score) => ScoreDetailsCard(
    score: score,
    onClose: () {},
    onNewTab: () {},
    fileActions: FileTabActions(
      onShare: () => asked.add('share'),
      onRearrange: () => asked.add('rearrange'),
      onCrop: () => asked.add('crop'),
      onOpenScore: (_) => asked.add('open'),
    ),
  );

  Future<void> openFile(WidgetTester tester) async {
    await tester.ensureVisible(find.text('File'));
    await tester.tap(find.text('File'));
    await tester.pump(const Duration(milliseconds: 300));
  }

  for (final (name, size) in [
    ('desktop', const Size(1280, 800)),
    ('tablet landscape', const Size(1180, 820)),
    ('tablet portrait', const Size(820, 1180)),
    ('narrow window', const Size(480, 700)),
    ('small window', const Size(430, 780)),
  ]) {
    testWidgets('the file history lays out on $name', (tester) async {
      final score = Library.shared.scores.first;
      PdfSources.shared.added(
        score.uid,
        const PdfSource(
          origin: PdfOrigin.cloud,
          name: 'minuet_scan.pdf',
          from: 'googleDrive',
          folder: 'Lessons',
        ),
      );
      await tester.runAsync(
        () => EarlierVersions.shared.keep(
          score,
          ink: const {},
          marks: const {},
          pdf: Uint8List(2048),
        ),
      );
      await pump(tester, size, card(score));
      await openFile(tester);

      expect(find.text('Now: minuet_scan.pdf'), findsOneWidget);
      expect(find.text('From Google Drive › Lessons'), findsOneWidget);
      expect(find.textContaining('Until '), findsOneWidget);
      expect(find.textContaining('30 days left'), findsOneWidget);
      // No account to look in: nothing to check.
      expect(find.text('Check for a newer copy'), findsNothing);

      for (final tool in ['Share a copy…', 'Rearrange', 'Crop']) {
        await tester.ensureVisible(find.text(tool));
        await tester.tap(find.text(tool));
      }
      expect(asked, ['share', 'rearrange', 'crop']);

      await tester.ensureVisible(find.byTooltip('More'));
      await tester.tap(find.byTooltip('More'));
      await tester.pump();
      expect(find.text('Open as a separate score'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('comparing two PDFs lays out on $name', (tester) async {
      final score = Library.shared.scores.firstWhere((s) => s.pages > 1);
      int? shift;
      await pump(
        tester,
        size,
        Padding(
          padding: const EdgeInsets.all(16),
          child: ReplacePdfView(
            score: score,
            to: NewPdf(
              bytes: Uint8List(3),
              pages: score.pages + 1,
              source: const PdfSource.file('minuet_urtext.pdf'),
            ),
            onReplace: (s) async => shift = s,
            onCancel: () {},
            onPickOther: () {},
          ),
        ),
      );
      expect(find.text('Now, page 1'), findsOneWidget);
      expect(find.text('New, page 1'), findsOneWidget);
      // The new file has a title page: old page 1 is its page 2.
      await tester.ensureVisible(find.byTooltip('Page after').last);
      await tester.tap(find.byTooltip('Page after').last);
      await tester.pump();
      expect(find.text('New, page 2'), findsOneWidget);
      // Looking further on, the two stay together.
      await tester.tap(find.byTooltip('Page after').first);
      await tester.pump();
      expect(find.text('Now, page 2'), findsOneWidget);
      expect(find.text('New, page 3'), findsOneWidget);
      await tester.tap(find.text('Replace'));
      await tester.pump();
      expect(shift, 1);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('a score from before says so', (tester) async {
    await pump(
      tester,
      const Size(1180, 820),
      card(Library.shared.scores.first),
    );
    await openFile(tester);
    expect(find.text('Now: PDF'), findsOneWidget);
    expect(find.text('Where it came from isn’t known'), findsOneWidget);
    expect(find.text('Restore'), findsNothing);
  });
}
