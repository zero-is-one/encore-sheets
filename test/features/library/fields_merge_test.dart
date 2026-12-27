import 'package:encore_sheets/core/library/library.dart';
import 'package:encore_sheets/core/models/music_library.dart';
import 'package:encore_sheets/core/models/score.dart';
import 'package:encore_sheets/core/values/value_merges.dart';
import 'package:encore_sheets/core/values/value_vocab.dart';
import 'package:encore_sheets/features/library/categories/field_name_row.dart';
import 'package:encore_sheets/features/library/categories/fields_dialog.dart';
import 'package:encore_sheets/features/library/categories/look_alike_card.dart';
import 'package:encore_sheets/features/reader/browse/filters/edit_fields.dart';
import 'package:encore_sheets/features/reader/browse/filters/score_filters.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/localized_app.dart';

const _my = MusicLibrary.starterUid;

void main() {
  late Library lib;
  late List<int> ids;

  Score score(int i) => lib.tryById(ids[i])!;
  List<String> composers() => [for (var i = 0; i < 4; i++) score(i).composer];

  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);
  setUp(() {
    ValueMerges.shared.load();
    lib = Library.shared = Library.sample();
    ids = [for (final s in lib.scores.take(4)) s.id];
    const names = ['Johann Sebastian Bach', 'J.S. Bach', 'J.S. Bach', 'Bach'];
    lib.updateAll([
      for (final (i, s) in lib.scores.indexed)
        s.copyWith(
          composer: i < 4 ? names[i] : 'Clara Vogel',
          era: i == 0 ? 'Folk song' : 'Traditional',
          tags: i == 1 ? ['Encore', 'Xmas'] : ['Encore'],
        ),
    ]);
  });

  Future<void> pump(
    WidgetTester tester, {
    Size size = const Size(1100, 900),
    ValueKind? field,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      LocalizedApp(
        home: Scaffold(
          body: FieldsPanel(libraryUid: _my, field: field),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, Finder what) async {
    await tester.ensureVisible(what);
    await tester.pumpAndSettle();
    await tester.tap(what);
    await tester.pumpAndSettle();
  }

  /// The toast's timer.
  Future<void> settle(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 15));
  }

  Finder card(String text) => find.descendant(
    of: find.byType(LookAlikeCard),
    matching: find.text(text),
  );
  Finder row(String name) =>
      find.ancestor(of: find.text(name), matching: find.byType(FieldNameRow));

  testWidgets('look-alikes merge into the kept name, with Undo', (
    tester,
  ) async {
    await pump(tester);
    expect(find.text('LOOK ALIKE · 1'), findsOneWidget);
    expect(
      find.textContaining('3 scores change to “Johann Sebastian Bach”.'),
      findsOneWidget,
    );
    await tap(tester, card('Merge'));
    expect(composers().toSet(), {'Johann Sebastian Bach'});
    expect(find.byType(LookAlikeCard), findsNothing);

    await tap(tester, find.text('Undo'));
    expect(composers().last, 'Bach');
    expect(find.byType(LookAlikeCard), findsOneWidget);
    await settle(tester);
  });

  testWidgets('a name left out stays, and another can be kept', (tester) async {
    await pump(tester);
    await tap(tester, card('Bach'));
    await tap(tester, card('Keep'));
    expect(find.textContaining('1 score changes to “J.S. Bach”.'), findsOne);
    await tap(tester, card('Merge'));
    expect(composers(), ['J.S. Bach', 'J.S. Bach', 'J.S. Bach', 'Bach']);
    // Left out, so it isn't asked about again.
    expect(find.byType(LookAlikeCard), findsNothing);
    await settle(tester);
  });

  testWidgets('Not the same is remembered until Ask again', (tester) async {
    await pump(tester);
    await tap(tester, card('Not the same'));
    expect(find.byType(LookAlikeCard), findsNothing);
    expect(composers().last, 'Bach');

    await tap(tester, find.text('Past merges'));
    await tap(tester, find.text('Ask again'));
    await tap(tester, find.byTooltip('Close').last);
    expect(find.byType(LookAlikeCard), findsOneWidget);
    await settle(tester);
  });

  testWidgets('names ticked by hand merge into a new one', (tester) async {
    await pump(tester, field: ValueKind.genres);
    expect(find.byType(LookAlikeCard), findsNothing);
    await tap(tester, find.text('Select to merge'));
    await tap(tester, row('Folk song'));
    await tap(tester, row('Traditional'));
    expect(find.text('2 selected'), findsOneWidget);
    await tap(tester, find.text('Merge…'));
    expect(find.text('Merge 2 names'), findsOneWidget);
    await tap(tester, find.text('Use another name…'));
    await tester.enterText(find.byType(TextField).last, 'Folk');
    await tester.pumpAndSettle();
    await tap(tester, find.text('Merge'));
    expect({for (final s in lib.scores) s.era}, {'Folk'});
    expect(find.text('Select to merge'), findsNothing);
    expect(row('Folk'), findsOneWidget);
    await settle(tester);
  });

  testWidgets('a rename, and one to a name that is there', (tester) async {
    await pump(tester, field: ValueKind.tags);
    Future<void> rename(String from, String to, String button) async {
      await tap(
        tester,
        find.descendant(
          of: row(from),
          matching: find.byTooltip('Value options'),
        ),
      );
      await tap(tester, find.text('Rename…'));
      await tester.enterText(find.byType(TextField).last, to);
      await tester.pumpAndSettle();
      await tap(tester, find.text(button));
    }

    await rename('Xmas', 'Christmas', 'Rename');
    expect(score(1).tags, ['Encore', 'Christmas']);
    expect(find.text('Renamed “Xmas” to “Christmas”'), findsOneWidget);
    await rename('Christmas', 'Encore', 'Merge');
    expect(score(1).tags, ['Encore']);

    // The first is under the second, so that one goes first.
    await tap(tester, find.text('Past merges'));
    expect(find.text('Undo the later merge first'), findsOneWidget);
    await tap(tester, find.text('Undo').first);
    expect(find.text('Undo the later merge first'), findsNothing);
    await tap(tester, find.text('Undo').first);
    expect(score(1).tags, ['Encore', 'Xmas']);
    await settle(tester);
  });

  testWidgets('the list narrows as you type; nothing overflows on a phone', (
    tester,
  ) async {
    await pump(tester, size: const Size(360, 640));
    expect(find.text('Your categories'.toUpperCase()), findsOneWidget);
    await tap(tester, find.text('Composer'));
    await tester.ensureVisible(find.text('Select to merge'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextField, 'Search').first,
      'vogel',
    );
    await tester.pumpAndSettle();
    expect(row('Clara Vogel'), findsOneWidget);
    expect(find.byType(FieldNameRow), findsOneWidget);
    await tap(tester, find.byTooltip('Back'));
    expect(find.text('Genre'), findsOneWidget);
  });

  testWidgets('a filter on a merged name follows it', (tester) async {
    late BuildContext context;
    await tester.pumpWidget(
      LocalizedApp(
        home: Builder(
          builder: (c) {
            context = c;
            return const Scaffold();
          },
        ),
      ),
    );
    var filters = const ScoreFilters(composers: {'Bach'}, tags: {'Xmas'});
    editFieldsOf(
      context,
      filters: () => filters,
      onChange: (f) => filters = f,
    )!(field: ValueKind.composers);
    await tester.pumpAndSettle();
    lib
      ..mergeValues(_my, ValueKind.composers, ['Bach'], 'J.S. Bach')
      ..mergeValues(_my, ValueKind.composers, ['J.S. Bach'], 'JSB');
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();
    expect(filters.composers, {'JSB'});
    expect(filters.tags, {'Xmas'});
    await settle(tester);
  });
}
