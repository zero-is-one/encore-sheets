import 'package:encore_sheets/features/reader/reader_models.dart';
import 'package:encore_sheets/features/reader/widgets/display_all_scores.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  testWidgets('All scores opens to shared switches and Reader settings', (
    tester,
  ) async {
    final p = ReaderPrefs();
    var settings = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: DisplayAllScores(
            prefs: p,
            onChanged: () {},
            onSettings: () => settings++,
          ),
        ),
      ),
    );
    expect(find.text('Swipe to turn'), findsNothing);
    await tester.tap(find.text('ALL SCORES'));
    await tester.pump();
    await tester.tap(find.text('Swipe to turn'));
    await tester.pump();
    expect(p.swipe, isFalse);
    await tester.tap(find.text('All reader settings'));
    expect(settings, 1);
  });
}
