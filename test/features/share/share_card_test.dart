import 'package:encore_sheets/core/sample_data/sample_library.dart';
import 'package:encore_sheets/features/reader/annotation/ink/ink_model.dart';
import 'package:encore_sheets/features/reader/annotation/layers/annotation_layer.dart';
import 'package:encore_sheets/features/reader/marks/score_marks.dart';
import 'package:encore_sheets/features/share/page_choice.dart';
import 'package:encore_sheets/features/share/share_card.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/localized_app.dart';

const _book = Score(id: 900, title: 'Songbook', pages: 252);

/// Adds a layer of [score]'s own called [name], with a stroke on it.
void _layer(Score score, String name, {bool visible = true}) {
  final layer = AnnotationLayer(name, visible: visible);
  ScoreInk.of(score.id)
    ..addOwnLayer(layer, at: 99)
    ..add(
      0,
      InkItem(
        kind: InkKind.pen,
        layer: layer.id,
        color: const Color(0xFFFF0000),
        width: 8,
        points: const [Offset(0.1, 0.5), Offset(0.9, 0.5)],
      ),
    );
}

void main() {
  setUp(() {
    GoogleFonts.config.allowRuntimeFetching = false;
    ScoreInk.clearCache();
    ScoreMarks.clearCache();
  });
  tearDown(() {
    ScoreInk.clearCache();
    ScoreMarks.clearCache();
  });

  Future<void> pump(
    WidgetTester tester,
    Widget card, {
    Size size = const Size(900, 900),
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      LocalizedApp(
        home: Scaffold(
          body: Stack(children: [Positioned.fill(child: card)]),
        ),
      ),
    );
  }

  Future<void> tap(WidgetTester tester, Finder f) async {
    await tester.tap(f);
    await tester.pumpAndSettle();
  }

  /// Opens the menu of the line called [line] and taps [choice] in it.
  Future<void> pick(WidgetTester tester, String line, String choice) async {
    await tap(tester, find.text(line));
    await tap(tester, find.text(choice).last);
  }

  ShareCard book({PageRange? open, bool print = false}) => print
      ? ShareCard.print(score: _book, openPages: open, onClose: () {})
      : ShareCard.score(score: _book, openPages: open, onClose: () {});

  testWidgets('a score: PDF or Encore file, and pages for the PDF', (
    tester,
  ) async {
    await pump(tester, book(open: (from: 47, to: 47)));
    expect(find.text('Share Songbook'), findsOneWidget);
    expect(find.text('What'), findsNothing);
    // Nothing is marked.
    expect(find.text('Markings'), findsNothing);
    expect(find.text('Share 252 pages'), findsOneWidget);
    // A tablet's share sheet saves files; there's no button for it.
    expect(find.byTooltip('Save to a file'), findsNothing);

    await tap(tester, find.text('Format'));
    expect(find.text('Others can open and edit it in Encore'), findsOneWidget);
    expect(find.text('Text list'), findsNothing);
    await tap(tester, find.text('Encore file'));
    expect(find.text('Share Encore file'), findsOneWidget);
    expect(find.text('Pages'), findsNothing);
  });

  testWidgets('From–to starts at the open page, and is typed', (tester) async {
    await pump(tester, book(open: (from: 47, to: 47)));
    await pick(tester, 'Pages', 'This page');
    expect(find.text('Share 1 page'), findsOneWidget);
    await pick(tester, 'Pages', 'From–to');
    expect(find.text('48 to 48 of 252'), findsOneWidget);

    final to = find.byType(TextField).last;
    // 1 comes before From on the way to 120.
    for (final text in ['1', '12', '120']) {
      await tester.enterText(to, text);
      await tester.pump();
    }
    expect(find.text('48 to 120 of 252'), findsOneWidget);
    expect(find.text('Share 73 pages'), findsOneWidget);
    // Past the end: the last page.
    await tester.enterText(to, '999');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(find.text('48 to 252 of 252'), findsOneWidget);
    // From past To takes it along.
    await tester.enterText(to, '50');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    await tester.enterText(find.byType(TextField).first, '60');
    await tester.pumpAndSettle();
    expect(find.text('60 to 60 of 252'), findsOneWidget);
    await tap(tester, find.byTooltip('To: one page later'));
    expect(find.text('60 to 61 of 252'), findsOneWidget);
  });

  testWidgets('two pages showing are These pages; none, no such choice', (
    tester,
  ) async {
    await pump(tester, book(open: (from: 11, to: 12)));
    await pick(tester, 'Pages', 'These pages');
    expect(find.text('Share 2 pages'), findsOneWidget);
    await pump(tester, const SizedBox());
    await pump(tester, book());
    await tap(tester, find.text('Pages'));
    expect(find.text('This page'), findsNothing);
    expect(find.text('From–to'), findsOneWidget);
  });

  testWidgets('markings: the visible layers at first, each its own switch', (
    tester,
  ) async {
    _layer(_book, 'Breaths');
    _layer(_book, 'Fingerings', visible: false);
    _layer(_book, 'Conductor');
    await pump(tester, book());
    expect(find.text('2 chosen'), findsOneWidget);
    await tap(tester, find.text('Markings'));
    expect(find.text('Hidden in the reader'), findsOneWidget);
    // The menu stays open.
    await tap(tester, find.text('Fingerings'));
    expect(find.text('All'), findsNWidgets(2));
    await tap(tester, find.text('None'));
    expect(find.text('None'), findsNWidgets(2));
    await tap(tester, find.text('Visible'));
    expect(find.text('2 chosen'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.text('Fingerings'), findsNothing);
    expect(find.byType(ShareCard), findsOneWidget);
  });

  testWidgets('cut or pasted music can be left out', (tester) async {
    ScoreMarks.of(_book.id).cuts
        .add((page: 0, rect: const Rect.fromLTWH(0, 0, 0.5, 0.1)));
    await pump(tester, book());
    expect(find.text('All'), findsOneWidget);
    await pick(tester, 'Markings', 'Cut and pasted music');
    expect(find.text('None'), findsNWidgets(2));
  });

  testWidgets('a score in a setlist: What switches to the setlist and back', (
    tester,
  ) async {
    final setlist = sampleSetlists[0];
    await pump(
      tester,
      ShareCard.score(
        score: sampleScores[1],
        inSetlist: setlist,
        onClose: () {},
      ),
    );
    expect(find.text('Share ${sampleScores[1].title}'), findsOneWidget);
    await pick(tester, 'What', 'Setlist');
    expect(find.text('Share ${setlist.name}'), findsOneWidget);
    expect(find.text('Share ${setlist.pages} pages'), findsOneWidget);
    await pick(tester, 'Format', 'Text list');
    expect(find.text('Share text list'), findsOneWidget);
    // Back on a score, which has no text list.
    await pick(tester, 'What', 'This score');
    expect(find.text('Share text list'), findsNothing);
    expect(find.text('PDF'), findsOneWidget);
  });

  testWidgets('a setlist is one file, or one each', (tester) async {
    final setlist = sampleSetlists[0];
    await pump(tester, ShareCard.setlist(setlist: setlist, onClose: () {}));
    expect(find.text('What'), findsNothing);
    await pick(tester, 'Files', 'One each');
    final own = {...setlist.scoreIds}.length;
    expect(find.text('Share $own PDFs'), findsOneWidget);
    await pick(tester, 'Format', 'Encore file');
    expect(find.text('Share Encore file'), findsOneWidget);
    await pick(tester, 'Format', 'Spreadsheet');
    expect(find.text('Share ${setlist.scores.length} rows'), findsOneWidget);
  });

  testWidgets('several scores are a file each at first', (tester) async {
    await pump(
      tester,
      ShareCard.scores(scores: sampleScores.take(3).toList(), onClose: () {}),
    );
    expect(find.text('Share 3 scores'), findsOneWidget);
    expect(find.text('Share 3 PDFs'), findsOneWidget);
    await pick(tester, 'Format', 'Encore file');
    expect(find.text('Share 3 Encore files'), findsOneWidget);
  });

  testWidgets('the score list: all or filtered, and which columns', (
    tester,
  ) async {
    await pump(
      tester,
      ShareCard.library(
        scores: sampleScores,
        filtered: sampleScores.take(2).toList(),
        onClose: () {},
      ),
    );
    expect(find.text('Share score list'), findsOneWidget);
    expect(find.text('Format'), findsNothing);
    expect(find.text('Share ${sampleScores.length} rows'), findsOneWidget);
    await pick(tester, 'Scores', 'Filtered 2');
    expect(find.text('Share 2 rows'), findsOneWidget);

    await tap(tester, find.text('Columns'));
    await tap(tester, find.text('None'));
    await tester.tapAt(const Offset(5, 5));
    await tester.pumpAndSettle();
    // Nothing to make: the button is off.
    expect(find.text('None'), findsOneWidget);
    await tap(tester, find.text('Share 2 rows'));
    expect(find.text('Preparing…'), findsNothing);
  });

  testWidgets('Print has no format, and prints a setlist whole', (
    tester,
  ) async {
    await pump(tester, book(print: true));
    expect(find.text('Print Songbook'), findsOneWidget);
    expect(find.text('Format'), findsNothing);
    expect(find.text('Print 252 pages'), findsOneWidget);

    await pump(tester, const SizedBox());
    final setlist = sampleSetlists[0];
    await pump(
      tester,
      ShareCard.print(
        score: sampleScores[1],
        inSetlist: setlist,
        onClose: () {},
      ),
    );
    await pick(tester, 'What', 'Setlist');
    expect(find.text('Files'), findsNothing);
    expect(find.text('Print ${setlist.pages} pages'), findsOneWidget);
  });

  testWidgets('Share prepares the file first', (tester) async {
    var closed = false;
    await pump(
      tester,
      ShareCard.score(score: sampleScores[0], onClose: () => closed = true),
    );
    await pick(tester, 'Format', 'Encore file');
    await tester.tap(find.text('Share Encore file'));
    await tester.pump();
    expect(find.text('Preparing…'), findsOneWidget);
    expect(closed, isFalse);
  });

  testWidgets('computers save files too', (tester) async {
    await pump(tester, book());
    expect(find.byTooltip('Save to a file'), findsOneWidget);
    await pump(tester, const SizedBox());
    await pump(tester, book(print: true));
    expect(find.byTooltip('Save to a file'), findsNothing);
  }, variant: TargetPlatformVariant.desktop());

  testWidgets('fits a small window, title and button in view', (tester) async {
    _layer(_book, 'Breaths');
    await pump(tester, book(), size: const Size(320, 480));
    await pick(tester, 'Pages', 'From–to');
    await tap(tester, find.text('Format'));
    await tap(tester, find.text('PDF').last);
    await tester.ensureVisible(find.text('Markings'));
    await tap(tester, find.text('Markings'));
    expect(find.text('Breaths').hitTestable(), findsOneWidget);
    await tester.tapAt(const Offset(2, 2));
    await tester.pumpAndSettle();
    expect(find.text('Share Songbook').hitTestable(), findsOneWidget);
    expect(find.text('Share 1 page').hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
