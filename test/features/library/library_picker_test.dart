import 'package:encore_sheets/core/sample_data/sample_library.dart';
import 'package:encore_sheets/features/reader/browse/score_list_row.dart';
import 'package:encore_sheets/features/reader/browse/scores_popover.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/localized_app.dart';

Future<void> _pump(WidgetTester tester) async {
  tester.view.physicalSize = const Size(1200, 800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    LocalizedApp(
      home: Scaffold(
        body: ScoresPopover(
          current: sampleScores.first,
          top: 0,
          onDismiss: () {},
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);
  setUp(() => Library.shared = Library.sample());

  testWidgets('the Scores list shows only the chosen library', (tester) async {
    final lib = Library.shared;
    final band = lib.addLibrary('Big Band');
    lib
      ..setScoresInLibrary([lib.scores.last.id], band.uid, on: true)
      ..switchLibrary('');
    await _pump(tester);
    expect(find.text('All Libraries'), findsOneWidget);
    final all = tester.widgetList(find.byType(ScoreListRow)).length;
    expect(all, greaterThan(1));

    await tester.tap(find.byTooltip('Choose library'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Big Band').last);
    await tester.pumpAndSettle();
    expect(lib.current, band.uid);
    expect(find.text('Big Band'), findsOneWidget);
    expect(find.byType(ScoreListRow), findsOneWidget);
    expect(find.text(lib.scores.last.title), findsWidgets);
  });
}
