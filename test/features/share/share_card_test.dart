import 'package:encore_sheets/core/sample_data/sample_library.dart';
import 'package:encore_sheets/features/share/share_card.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/localized_app.dart';

Widget _host(Widget card) => LocalizedApp(
  home: Scaffold(
    body: Stack(children: [Positioned.fill(child: card)]),
  ),
);

void main() {
  setUp(() => GoogleFonts.config.allowRuntimeFetching = false);

  Future<void> pump(WidgetTester tester, Widget card) async {
    tester.view.physicalSize = const Size(1200, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_host(card));
  }

  testWidgets('score formats, with no Copy link, Print or expiry', (
    tester,
  ) async {
    await pump(tester, ShareCard.score(score: sampleScores[1], onClose: () {}));
    for (final t in ['PDF with markings', 'Clean PDF', 'Encore file']) {
      expect(find.text(t), findsOneWidget);
    }
    expect(find.text('Text list'), findsNothing);
    // Not open from a setlist: no This score / Setlist tabs.
    expect(find.text('This score'), findsNothing);
    await tester.tap(find.text('Encore file'));
    await tester.pump();
    expect(find.text('Copy link'), findsNothing);
    expect(find.text('Print'), findsNothing);
    expect(find.text('Link expires'), findsNothing);
  });

  testWidgets('Encore file: Share prepares the file', (tester) async {
    var closed = false;
    final toasts = <String>[];
    await pump(
      tester,
      ShareCard.score(
        score: sampleScores[0],
        onClose: () => closed = true,
        onToast: toasts.add,
      ),
    );
    await tester.tap(find.text('Encore file'));
    await tester.pump();

    await tester.tap(find.text('Share…'));
    await tester.pump();
    // Builds the file before the share sheet opens.
    expect(find.text('Preparing…'), findsOneWidget);
    expect(closed, isFalse);
    expect(toasts, isEmpty);
  });

  testWidgets('score in a setlist: tabs switch to the setlist and back', (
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
    // Starts on the score.
    expect(find.text('SHARE SCORE'), findsOneWidget);
    expect(find.text(sampleScores[1].title), findsOneWidget);
    expect(find.text('Clean PDF'), findsOneWidget);
    expect(find.text('Combined PDF'), findsNothing);

    await tester.tap(find.text('Setlist'));
    await tester.pump();
    expect(find.text('SHARE SETLIST'), findsOneWidget);
    expect(find.text(setlist.name), findsOneWidget);
    expect(find.text('Combined PDF'), findsOneWidget);
    expect(find.text('Clean PDF'), findsNothing);
    // The first setlist format is selected: its preview shows.
    expect(find.textContaining('1. Prelude in C Major'), findsOneWidget);

    await tester.tap(find.text('This score'));
    await tester.pump();
    expect(find.text('SHARE SCORE'), findsOneWidget);
    expect(find.text('PDF with markings'), findsOneWidget);
  });

  testWidgets('setlist offers a text list with a preview', (tester) async {
    await pump(
      tester,
      ShareCard.setlist(setlist: sampleSetlists[0], onClose: () {}),
    );
    expect(find.text('Combined PDF'), findsOneWidget);
    expect(find.text('Package'), findsOneWidget);
    expect(
      find.textContaining('1. Prelude in C Major — J. S. Bach'),
      findsOneWidget,
    );
  });
}
