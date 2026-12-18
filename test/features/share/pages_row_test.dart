import 'package:encore_sheets/core/sample_data/sample_library.dart';
import 'package:encore_sheets/features/share/page_choice.dart';
import 'package:encore_sheets/features/share/share_card.dart';
import 'package:encore_sheets/features/share/widgets/print_choice_dialog.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/localized_app.dart';

const _book = Score(id: 900, title: 'Songbook', pages: 214);

void main() {
  setUp(() => GoogleFonts.config.allowRuntimeFetching = false);

  void size(WidgetTester tester, Size size) {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  /// Opens the print dialog; the function gives its answer.
  Future<PrintChoice? Function()> openPrint(
    WidgetTester tester, {
    Score score = _book,
    PageRange openPages = (from: 11, to: 11),
    Setlist? setlist,
    Size window = const Size(900, 900),
  }) async {
    size(tester, window);
    PrintChoice? answer;
    await tester.pumpWidget(
      LocalizedApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () async => answer = await askPrintChoice(
              context,
              score: score,
              openPages: openPages,
              setlist: setlist,
            ),
            child: const Text('open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    return () => answer;
  }

  Future<void> tap(WidgetTester tester, Finder f) async {
    await tester.tap(f);
    await tester.pumpAndSettle();
  }

  testWidgets('print: all pages, this page, then a range', (tester) async {
    final answer = await openPrint(tester);
    expect(find.text('Print 214 pages'), findsOneWidget);
    expect(find.text('From'), findsNothing);
    await tap(tester, find.text('This page'));
    expect(find.text('Print 1 page'), findsOneWidget);
    await tap(tester, find.text('From–to'));
    await tap(tester, find.byTooltip('To: one page later'));
    await tap(tester, find.text('Print 2 pages'));
    expect(answer()?.pages, (from: 11, to: 12));
  });

  testWidgets('a typed page counts as typed, and keeps the other end', (
    tester,
  ) async {
    final answer = await openPrint(tester);
    await tap(tester, find.text('From–to'));
    final to = find.byType(TextField).last;
    // 1 comes before From on the way to 120.
    for (final text in ['1', '12', '120']) {
      await tester.enterText(to, text);
      await tester.pump();
    }
    expect(find.text('12'), findsOneWidget);
    expect(find.text('Print 109 pages'), findsOneWidget);
    // Past the end: the last page, once done typing.
    await tester.enterText(to, '999');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(find.text('214'), findsOneWidget);
    await tap(tester, find.text('Print 203 pages'));
    expect(answer()?.pages, (from: 11, to: 213));
  });

  testWidgets('two pages showing are These pages', (tester) async {
    await openPrint(tester, openPages: (from: 11, to: 12));
    await tap(tester, find.text('These pages'));
    expect(find.text('Print 2 pages'), findsOneWidget);
  });

  testWidgets('no row for a one-page score or a whole setlist', (tester) async {
    await openPrint(tester, score: const Score(id: 901, title: 'Short'));
    expect(find.text('All pages'), findsNothing);
    expect(find.text('Print 1 page'), findsOneWidget);
    await tap(tester, find.text('Cancel'));

    final answer = await openPrint(tester, setlist: sampleSetlists[0]);
    await tap(tester, find.text('This page'));
    await tap(tester, find.text('Whole setlist'));
    expect(find.text('All pages'), findsNothing);
    await tap(tester, find.textContaining(RegExp(r'^Print \d+ pages$')));
    expect(answer()?.wholeSetlist, isTrue);
    expect(answer()?.pages, isNull);
  });

  testWidgets('fits a narrow window', (tester) async {
    await openPrint(tester, window: const Size(320, 480));
    await tap(tester, find.text('From–to'));
    expect(tester.takeException(), isNull);
  });

  testWidgets('share: for the PDFs, not an Encore file', (tester) async {
    size(tester, const Size(360, 1200));
    await tester.pumpWidget(
      LocalizedApp(
        home: Scaffold(
          body: ShareCard.score(score: _book, onClose: () {}),
        ),
      ),
    );
    // Shared from a list: no page is open.
    expect(find.text('This page'), findsNothing);
    await tap(tester, find.text('From–to'));
    expect(find.text('Share 1 page'), findsOneWidget);
    await tap(tester, find.text('Encore file'));
    expect(find.text('From–to'), findsNothing);
    expect(find.text('Share…'), findsOneWidget);
    await tap(tester, find.text('Clean PDF'));
    expect(find.text('Share 1 page'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
