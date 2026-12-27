import 'package:encore_sheets/core/sample_data/sample_library.dart';
import 'package:encore_sheets/core/window_mode.dart';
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
          onEditMetadata: (_) {},
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _openMenu(WidgetTester tester) async {
  await tester.tap(find.byTooltip('Choose library'));
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);
  setUp(() => Library.shared = Library.sample());

  testWidgets('one library: a label with its menu, no All or Delete', (
    tester,
  ) async {
    await _pump(tester);
    expect(find.text('My library'), findsOneWidget);
    expect(find.text('All Libraries'), findsNothing);

    await _openMenu(tester);
    expect(find.text('My library'), findsNWidgets(2));
    expect(find.text('All Libraries'), findsNothing);
    expect(find.text('${Library.shared.scores.length}'), findsOneWidget);
    expect(find.text('New library…'), findsOneWidget);

    await tester.tap(find.byTooltip('Library options'));
    await tester.pumpAndSettle();
    expect(find.text('Rename library…'), findsOneWidget);
    expect(find.text('Delete library…'), findsNothing);
  });

  testWidgets('Share score list… offers all scores, or those found', (
    tester,
  ) async {
    await _pump(tester);
    final all = Library.shared.scores.length;
    await _openMenu(tester);
    await tester.tap(find.text('Share score list…'));
    await tester.pumpAndSettle();
    expect(find.text('Share $all rows'), findsOneWidget);
    // The list isn't narrowed: nothing to choose.
    expect(find.text('All $all'), findsNothing);
    await tester.tap(find.byTooltip('Close').last);
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Search'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'prelude');
    await tester.pumpAndSettle();
    await _openMenu(tester);
    await tester.tap(find.text('Share score list…'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('All $all'));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('Filtered'));
    await tester.pumpAndSettle();
    expect(find.text('Share $all rows'), findsNothing);
    expect(find.textContaining(RegExp(r'^Share \d+ rows?$')), findsOneWidget);
  });

  testWidgets("a score window's menu only shows the libraries", (tester) async {
    WindowMode.scoreWindow = true;
    addTearDown(() => WindowMode.scoreWindow = false);
    await _pump(tester);
    await _openMenu(tester);
    expect(find.text('My library'), findsNWidgets(2));
    expect(find.text('New library…'), findsNothing);
    expect(find.byTooltip('Library options'), findsNothing);
  });

  testWidgets('more libraries: a row of names that switches', (tester) async {
    final lib = Library.shared;
    final band = lib.addLibrary('Big Band');
    lib.setScoresInLibrary([lib.scores.last.id], band.uid, on: true);
    await _pump(tester);
    for (final name in ['All Libraries', 'My library', 'Big Band']) {
      expect(find.text(name), findsOneWidget);
    }
    expect(find.byType(ScoreListRow), findsOneWidget);

    await tester.tap(find.text('All Libraries'));
    await tester.pumpAndSettle();
    expect(lib.current, '');
    expect(find.byType(ScoreListRow), findsWidgets);

    await tester.tap(find.text('My library'));
    await tester.pumpAndSettle();
    expect(lib.current, MusicLibrary.starterUid);
  });

  testWidgets('names that do not fit fall back to the label', (tester) async {
    final lib = Library.shared;
    for (var i = 0; i < 8; i++) {
      lib.addLibrary('A rather long ensemble name $i');
    }
    await _pump(tester);
    expect(find.text('A rather long ensemble name 7'), findsOneWidget);
    expect(find.text('My library'), findsNothing);
    await _openMenu(tester);
    expect(find.text('My library'), findsOneWidget);
  });

  testWidgets('a library is deleted from its ⋯ menu', (tester) async {
    final lib = Library.shared;
    final band = lib.addLibrary('Big Band');
    await _pump(tester);
    await _openMenu(tester);
    await tester.tap(find.byTooltip('Library options').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete library…'));
    await tester.pumpAndSettle();
    expect(find.text('Delete “Big Band”?'), findsOneWidget);
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    expect(lib.libraryByUid(band.uid), isNull);
    expect(lib.hasOneLibrary, isTrue);
    expect(find.text('My library'), findsOneWidget);
  });
}
