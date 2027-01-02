import 'package:encore_sheets/core/sample_data/sample_library.dart';
import 'package:encore_sheets/features/library/widgets/library_options.dart';
import 'package:encore_sheets/features/reader/browse/add_to_setlist_menu.dart';
import 'package:encore_sheets/features/reader/browse/add_to_setlist_row.dart';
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
              key: UniqueKey(),
              scoreIds: ids,
              size: Size(width, 590),
              onDone: () {},
              onBack: () {},
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Finder inRow(String setlist, String text) => find.descendant(
    of: find.ancestor(
      of: find.text(setlist),
      matching: find.byType(AddToSetlistRow),
    ),
    matching: find.text(text),
  );

  Future<void> tap(WidgetTester tester, Finder what) async {
    await tester.tap(what);
    await tester.pumpAndSettle();
  }

  List<String> names(WidgetTester tester) => [
    for (final r in tester.widgetList<AddToSetlistRow>(
      find.byType(AddToSetlistRow),
    ))
      r.setlist.name,
  ];

  testWidgets('Add puts the score at the end and says its place; the row '
      'stays until the menu opens again', (tester) async {
    final l = save('Recital', [b]);
    await pump(tester, [a]);
    expect(find.text('Already in'), findsNothing);
    await tap(tester, inRow('Recital', 'Add'));
    expect(scoresOf(l), [b, a]);
    expect(inRow('Recital', '2 of 2'), findsOneWidget);
    expect(inRow('Recital', 'Added'), findsOneWidget);
    expect(find.text('Already in'), findsNothing);
    await pump(tester, [a]);
    expect(find.text('Already in'), findsOneWidget);
    expect(find.text('Last used'), findsNothing);
  });

  testWidgets('Added takes it out, and Undo puts it back in its place', (
    tester,
  ) async {
    final l = save('Recital', [a, b]);
    await pump(tester, [a]);
    await tap(tester, inRow('Recital', 'Added'));
    expect(scoresOf(l), [b]);
    expect(find.text('Removed from Recital'), findsOneWidget);
    await tap(tester, find.text('Undo'));
    expect(scoresOf(l), [a, b]);
    expect(inRow('Recital', '1 of 2'), findsOneWidget);
  });

  testWidgets('Undo goes once the setlist has changed since', (tester) async {
    save('Recital', [a, b]);
    await pump(tester, [a]);
    await tap(tester, inRow('Recital', 'Added'));
    await tap(tester, inRow('Recital', 'Add'));
    expect(find.text('Undo'), findsNothing);
  });

  testWidgets('with only some of the scores in it, it adds the rest', (
    tester,
  ) async {
    final l = save('Recital', [b]);
    await pump(tester, [a, b]);
    expect(inRow('Recital', '1 of 2 in it'), findsOneWidget);
    await tap(tester, inRow('Recital', 'Add 1'));
    expect(scoresOf(l), [b, a]);
    expect(inRow('Recital', 'All 2 in it'), findsOneWidget);
  });

  testWidgets('lists the five changed last, newest first', (tester) async {
    final first = save('Set 0', [b]);
    for (var i = 1; i < 7; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 2)),
      );
      save('Set $i', [b]);
    }
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 2)),
    );
    Library.shared.saveSetlist(first);
    await pump(tester, [a]);
    expect(names(tester), ['Set 0', 'Set 6', 'Set 5', 'Set 4', 'Set 3']);
  });

  testWidgets('many that have the score fold after three', (tester) async {
    for (var i = 0; i < 6; i++) {
      save('Set $i', [a]);
    }
    await pump(tester, [a]);
    expect(names(tester), hasLength(3));
    await tap(tester, find.text('3 more'));
    expect(names(tester), hasLength(6));
  });

  testWidgets('All setlists has the folders, which say how many have the '
      'score and open in place; the arrow goes back', (tester) async {
    save('First', [a], folder: 'Weddings');
    save('Second', [b], folder: 'Weddings');
    await pump(tester, [a]);
    await tap(tester, find.text('All setlists'));
    expect(find.text('First'), findsNothing);
    expect(find.text('in 1'), findsOneWidget);
    await tap(tester, find.text('Weddings'));
    expect(find.text('First'), findsOneWidget);
    expect(find.text('in 1'), findsNothing);
    await tap(tester, inRow('Second', 'Add'));
    await tap(tester, find.byTooltip('Back'));
    expect(find.text('Last used'), findsNothing);
    expect(names(tester), unorderedEquals(['First', 'Second']));
    // Closed again: every test shares the open folders.
    await tap(tester, find.text('All setlists'));
    await tap(tester, find.text('Weddings'));
  });

  testWidgets('searching looks through every setlist, and can make one with '
      'that name', (tester) async {
    save('First', [b], folder: 'Weddings');
    save('Other', [b]);
    await pump(tester, [a]);
    await tester.enterText(find.byType(TextField), 'fir');
    await tester.pumpAndSettle();
    expect(names(tester), ['First']);
    expect(find.text('1 score · Weddings'), findsOneWidget);
    await tap(tester, find.text('New setlist “fir”'));
    final made = Library.shared.setlists.firstWhere((l) => l.name == 'fir');
    expect(made.scoreIds, [a]);
  });

  testWidgets('without setlists it offers a new one', (tester) async {
    await pump(tester, [a]);
    expect(find.byType(TextField), findsNothing);
    await tester.tap(find.text('New setlist with this'));
    expect(Library.shared.setlists.single.scoreIds, [a]);
  });

  testWidgets('with several libraries, they follow All setlists; it fits a '
      'phone', (tester) async {
    Library.shared
      ..addLibrary('Choir')
      ..switchLibrary('');
    save('Recital', [b]);
    await pump(tester, [a], width: 336);
    expect(find.byType(ScoreLibraryOptions), findsNothing);
    await tap(tester, find.text('All setlists'));
    expect(find.byType(ScoreLibraryOptions), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
