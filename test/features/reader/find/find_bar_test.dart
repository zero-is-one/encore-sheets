import 'package:encore_sheets/features/reader/find/find_bar.dart';
import 'package:encore_sheets/features/reader/find/score_search.dart';
import 'package:encore_sheets/features/reader/marks/score_marks.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  test('finds text, annotations and bookmarks, in page order', () {
    final marks = ScoreMarks.of(1);
    final hits = findInScore('minuet', marks);
    expect(
      hits.map((h) => h.page),
      orderedEquals([...hits.map((h) => h.page)]..sort()),
    );
    expect(hits.any((h) => h.source == FindSource.bookmark), isTrue);
    expect(hits.any((h) => h.source == FindSource.text), isTrue);
    expect(findInScore('  ', marks), isEmpty);
  });

  testWidgets('typing lists matches; next steps through them', (tester) async {
    FindHit? hit;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: FindBar(
              search: (q) => findInScore(q, ScoreMarks.of(1)),
              onHit: (h) => hit = h,
              onClose: () {},
            ),
          ),
        ),
      ),
    );
    await tester.enterText(find.byType(TextField), 'fine');
    await tester.pump();
    expect(find.text('2 found'), findsOneWidget);
    await tester.tap(find.byTooltip('Next'));
    await tester.pump();
    expect(find.text('1 of 2'), findsOneWidget);
    expect(hit?.page, 1);
  });
}
