import 'package:encore_sheets/core/sample_data/sample_library.dart';
import 'package:encore_sheets/features/library/widgets/library_options.dart';
import 'package:encore_sheets/features/reader/browse/scores_popover.dart';
import 'package:encore_sheets/features/reader/browse/setlist_running_order.dart';
import 'package:encore_sheets/features/reader/browse/setlists_popover.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../../../helpers/localized_app.dart';

Future<void> _pumpSetlists(WidgetTester tester, Size size) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    LocalizedApp(
      home: Scaffold(
        body: SetlistsPopover(
          setlist: null,
          top: 0,
          onDismiss: () {},
          onNewTab: (_) {},
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);
  setUp(() => Library.shared = Library.sample());

  testWidgets('a setlist row\'s wide menu shows its running order; picking '
      'a score moves Open there', (tester) async {
    await _pumpSetlists(tester, const Size(1200, 1000));
    final setlist = Library.shared.visibleSetlists.firstWhere(
      (l) => l.availableEntries.length > 1,
    );
    await tester.longPress(find.text(setlist.name));
    await tester.pumpAndSettle();

    expect(find.byType(SetlistRunningOrder), findsOneWidget);
    expect(
      find.text('Open at ${setlist.resumeEntry!.slot + 1}'),
      findsOneWidget,
    );
    expect(find.text('Select multiple'), findsOneWidget);
    expect(find.text('Delete setlist'), findsOneWidget);

    final second = setlist.availableEntries[1];
    await tester.tap(
      find.descendant(
        of: find.byType(SetlistRunningOrder),
        matching: find.text(second.score.title),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Open at ${second.slot + 1}'), findsOneWidget);
  });

  testWidgets('without room, the setlist menu is the narrow list', (
    tester,
  ) async {
    await _pumpSetlists(tester, const Size(500, 900));
    final setlist = Library.shared.visibleSetlists.first;
    await tester.longPress(find.text(setlist.name));
    await tester.pumpAndSettle();

    expect(find.byType(SetlistRunningOrder), findsNothing);
    expect(find.text('New tab'), findsOneWidget);
    expect(find.text('Select multiple'), findsOneWidget);
  });

  testWidgets('with two libraries, a score menu\'s Libraries opens them in '
      'its place', (tester) async {
    Library.shared
      ..addLibrary('Choir')
      ..switchLibrary('');
    tester.view.physicalSize = const Size(1200, 1400);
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
            onNewTab: (_) {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.longPress(find.text(sampleScores[1].title).first);
    // The wide menu's page is still loading: no settling.
    await tester.pump();
    await tester.tap(find.text('Libraries'));
    await tester.pump();
    expect(find.byType(ScoreLibraryOptions), findsOneWidget);
    expect(find.text('Select multiple'), findsNothing);
  });
}
