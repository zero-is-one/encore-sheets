import 'package:encore_sheets/core/sample_data/sample_library.dart';
import 'package:encore_sheets/features/library/widgets/library_options.dart';
import 'package:encore_sheets/features/reader/browse/add_to_setlist_menu.dart';
import 'package:encore_sheets/features/reader/widgets/score_menus.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../../../helpers/localized_app.dart';

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  final a = sampleScores[0].id;
  final b = sampleScores[1].id;

  Setlist save(String name, List<int> ids, {String folder = ''}) =>
      Library.shared.saveSetlist(
        Setlist(id: 'new', name: name, meta: '', scoreIds: ids, folder: folder),
      );

  List<int> scoresOf(Setlist l) => Library.shared.setlistById(l.id)!.scoreIds;

  setUp(() {
    Library.shared = Library.sample();
    for (final l in [...Library.shared.setlists]) {
      Library.shared.deleteSetlist(l.id);
    }
  });
  tearDown(() => Library.shared = Library.sample());

  Future<void> pump(
    WidgetTester tester,
    List<int> ids, {
    double width = 420,
  }) async {
    await tester.pumpWidget(
      LocalizedApp(
        home: Scaffold(
          body: SizedBox(
            width: width,
            child: AddToSetlistMenu(
              scoreIds: ids,
              size: Size(width, 580),
              onDone: () {},
              onBack: () {},
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('a tap adds the score at the end and says its place; another '
      'takes it out', (tester) async {
    final l = save('Recital', [b]);
    await pump(tester, [a]);
    await tester.tap(find.text('Recital'));
    await tester.pumpAndSettle();
    expect(scoresOf(l), [b, a]);
    expect(find.text('2 of 2'), findsOneWidget);
    await tester.tap(find.text('Recital'));
    await tester.pumpAndSettle();
    expect(scoresOf(l), [b]);
    expect(find.text('2 of 2'), findsNothing);
  });

  testWidgets('with only some of the scores in it, a tap adds the rest', (
    tester,
  ) async {
    final l = save('Recital', [b]);
    await pump(tester, [a, b]);
    expect(
      tester.getSemantics(find.text('Recital')),
      isSemantics(isCheckStateMixed: true),
    );
    await tester.tap(find.text('Recital'));
    await tester.pumpAndSettle();
    expect(scoresOf(l), [b, a]);
  });

  testWidgets('a closed folder says how many of its setlists have the score, '
      'and opens in place', (tester) async {
    save('First', [a], folder: 'Weddings');
    save('Second', [b], folder: 'Weddings');
    await pump(tester, [a]);
    expect(find.text('First'), findsNothing);
    expect(find.text('in 1'), findsOneWidget);
    await tester.tap(find.text('Weddings'));
    await tester.pumpAndSettle();
    expect(find.text('First'), findsOneWidget);
    expect(find.text('Second'), findsOneWidget);
    expect(find.text('in 1'), findsNothing);
  });

  testWidgets('searching finds setlists inside closed folders', (tester) async {
    save('First', [a], folder: 'Weddings');
    save('Other', [b]);
    await pump(tester, [a]);
    await tester.tap(find.byTooltip('Search'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'fir');
    await tester.pumpAndSettle();
    expect(find.text('First'), findsOneWidget);
    expect(find.text('Other'), findsNothing);
  });

  testWidgets('without setlists it offers a new one', (tester) async {
    await pump(tester, [a]);
    await tester.tap(find.byType(NewSetlistWithThisButton));
    expect(Library.shared.setlists.single.scoreIds, [a]);
  });

  testWidgets('with several libraries, they follow the setlists; it fits a '
      'phone', (tester) async {
    Library.shared
      ..addLibrary('Choir')
      ..switchLibrary('');
    save('Recital', [b]);
    await pump(tester, [a], width: 336);
    expect(find.byType(ScoreLibraryOptions), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
