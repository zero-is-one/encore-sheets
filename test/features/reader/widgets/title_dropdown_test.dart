import 'package:encore_sheets/core/sample_data/sample_library.dart';
import 'package:encore_sheets/features/reader/widgets/title_dropdown.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../../../helpers/localized_app.dart';

final _setlist = sampleSetlists.first;

Future<void> _pump(WidgetTester tester) async {
  tester.view.physicalSize = const Size(1000, 900);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final score = Library.shared.byId(_setlist.scoreIds[1]);
  await tester.pumpWidget(
    LocalizedApp(
      home: Scaffold(
        body: Stack(
          children: [
            Positioned(
              left: 0,
              right: 0,
              top: 0,
              child: TitleDropdown(
                score: score,
                setlist: _setlist,
                slot: 1,
                top: 0,
                onPickPiece: (_) {},
                onEditScore: (_) {},
                onEditSetlist: (_) {},
                onEdited: (_) {},
                onDismiss: () {},
              ),
            ),
          ],
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);
  setUp(() => Library.shared = Library.sample());

  testWidgets('opens on the setlist, This score shows the score card', (
    tester,
  ) async {
    await _pump(tester);
    final score = Library.shared.byId(_setlist.scoreIds[1]);
    expect(find.text('OPEN'), findsOneWidget);
    expect(find.text('This score'), findsOneWidget);

    await _tap(tester, find.text('This score'));
    expect(find.text('OPEN'), findsNothing);
    expect(find.text(score.title), findsOneWidget);
    expect(find.text('${score.pages} pages'), findsOneWidget);

    // The link to the setlist being read goes back to its tab.
    await _tap(tester, find.text(_setlist.name));
    expect(find.text('OPEN'), findsOneWidget);
  });
}
