import 'package:encore_sheets/core/sample_data/sample_library.dart';
import 'package:encore_sheets/features/reader/score_details/details_chips.dart';
import 'package:encore_sheets/features/reader/score_details/score_details_card.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../../../helpers/localized_app.dart';

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  Future<Score> pump(WidgetTester tester, Size size) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final score = Library.shared.scores.first;
    await tester.pumpWidget(
      LocalizedApp(
        home: Scaffold(
          body: ScoreDetailsCard(
            score: score,
            page: 2,
            pageCount: score.pages,
            onClose: () {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return score;
  }

  for (final (name, size) in [
    ('desktop', const Size(1280, 800)),
    ('tablet landscape', const Size(1180, 820)),
    ('tablet portrait', const Size(820, 1180)),
    ('narrow window', const Size(480, 700)),
  ]) {
    testWidgets('header, tabs and every pane lay out on $name', (tester) async {
      final score = await pump(tester, size);
      expect(find.text(score.title), findsWidgets);
      expect(find.textContaining('Page 3 of'), findsOneWidget);
      for (final tab in ['Setlists', 'Audio', 'MIDI', 'Properties']) {
        await tester.tap(find.text(tab).first);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      }
    });
  }

  testWidgets('a tag typed into Add is saved, and its ✕ takes it out', (
    tester,
  ) async {
    final score = await pump(tester, const Size(1280, 800));
    final tags = find.byWidgetPredicate(
      (w) => w is DetailsChips && w.label == 'Tags',
    );
    await tester.tap(find.descendant(of: tags, matching: find.text('Add')));
    await tester.pump();
    await tester.enterText(
      find.descendant(of: tags, matching: find.byType(TextField)),
      'encore, warm-up',
    );
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    final saved = Library.shared.tryById(score.id)!.tags;
    expect(saved, containsAll(['encore', 'warm-up']));

    final chip = find.ancestor(
      of: find.text('encore'),
      matching: find.byType(Row),
    );
    await tester.tap(
      find.descendant(of: chip.first, matching: find.byType(InkWell)),
    );
    await tester.pump();
    expect(Library.shared.tryById(score.id)!.tags, isNot(contains('encore')));
  });
}
