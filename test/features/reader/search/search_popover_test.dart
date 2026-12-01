import 'package:encore_sheets/core/sample_data/sample_library.dart';
import 'package:encore_sheets/features/reader/search/recent_searches.dart';
import 'package:encore_sheets/features/reader/search/search_cards.dart';
import 'package:encore_sheets/features/reader/search/search_columns.dart';
import 'package:encore_sheets/features/reader/search/search_popover.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../../../helpers/localized_app.dart';

Future<void> _pump(WidgetTester tester, Size size) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    LocalizedApp(
      home: Scaffold(
        // As in the reader: the keyboard isn't taken out of the body, and
        // the reader holds focus for its keys and pedals.
        resizeToAvoidBottomInset: false,
        body: Focus(
          autofocus: true,
          child: SearchPopover(
            current: Library.shared.scores.first,
            setlist: null,
            onDismiss: () {},
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);
  setUp(() {
    Library.shared = Library.sample();
    RecentSearches.shared
      ..clear()
      ..setHeight(null)
      ..add('nocturne');
  });

  testWidgets('wide: three columns, field focused, typing narrows', (
    tester,
  ) async {
    await _pump(tester, const Size(1280, 800));
    expect(find.byType(SearchColumns), findsOneWidget);
    expect(find.text('RECENT SEARCHES'), findsOneWidget);
    expect(find.text('RECENT SCORES'), findsOneWidget);
    expect(find.text('SETLISTS'), findsOneWidget);
    expect(find.text('nocturne'), findsOneWidget);
    final field = tester.widget<TextField>(find.byType(TextField));
    expect(field.focusNode!.hasFocus, isTrue);

    await tester.enterText(find.byType(TextField), 'elise');
    await tester.pumpAndSettle();
    expect(find.text('SCORES'), findsOneWidget);
    expect(find.text('Für Elise'), findsOneWidget);
    expect(find.text('Minuet in G Major'), findsNothing);
  });

  testWidgets('a past search fills the field', (tester) async {
    await _pump(tester, const Size(1280, 800));
    await tester.tap(find.text('nocturne'));
    await tester.pumpAndSettle();
    expect(
      tester.widget<TextField>(find.byType(TextField)).controller!.text,
      'nocturne',
    );
  });

  testWidgets('stops above the keyboard', (tester) async {
    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    addTearDown(tester.view.resetViewInsets);
    await _pump(tester, const Size(1280, 800));
    expect(
      tester.getRect(find.byType(SearchColumns)).bottom,
      lessThanOrEqualTo(800 - 300),
    );
  });

  testWidgets('narrow: rows of cards', (tester) async {
    await _pump(tester, const Size(390, 844));
    expect(find.byType(SearchCards), findsOneWidget);
    expect(find.byType(SearchColumns), findsNothing);
  });

  testWidgets('dragging the bottom edge resizes it and is remembered', (
    tester,
  ) async {
    await _pump(tester, const Size(1280, 800));
    final panel = find.byType(SizedBox).first;
    final before = tester.getSize(panel).height;
    final grip = tester.getRect(find.byType(SearchColumns)).bottomCenter;
    await tester.dragFrom(grip + const Offset(0, 12), const Offset(0, -200));
    await tester.pumpAndSettle();
    final saved = RecentSearches.shared.height;
    expect(saved, isNotNull);
    expect(saved, lessThan(before));
  });
}
