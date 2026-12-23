import 'package:encore_sheets/core/sample_data/sample_library.dart';
import 'package:encore_sheets/core/window_mode.dart';
import 'package:encore_sheets/features/reader/browse/select_check.dart';
import 'package:encore_sheets/features/reader/browse/setlists_popover.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../../../helpers/localized_app.dart';

Future<void> _pump(WidgetTester tester) async {
  tester.view.physicalSize = const Size(1200, 1000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    LocalizedApp(
      home: Scaffold(
        body: SetlistsPopover(setlist: null, top: 0, onDismiss: () {}),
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

  testWidgets('long-press selects a setlist; Delete deletes, Undo brings '
      'them back', (tester) async {
    final lib = Library.shared;
    final [first, second, ...] = lib.visibleSetlists;
    final count = lib.setlists.length;
    await _pump(tester);
    expect(find.byType(SelectCheck), findsNothing);

    await tester.longPress(find.text(first.name));
    await tester.pumpAndSettle();
    expect(find.text('1 selected'), findsOneWidget);
    await _tap(tester, find.text(second.name));
    expect(find.text('2 selected'), findsOneWidget);

    await _tap(tester, find.text('Delete'));
    expect(lib.setlists.length, count - 2);
    expect(lib.setlistById(first.id), isNull);
    expect(find.byType(SelectCheck), findsNothing);

    expect(find.text('Moved 2 setlists to Trash'), findsOneWidget);
    expect(find.text('Open Trash'), findsOneWidget);
    expect(lib.isSetlistTrashed(first.id), isTrue);
    await _tap(tester, find.text('Undo'));
    expect(lib.setlists.length, count);
    expect(find.text(first.name), findsOneWidget);
    expect(find.text(second.name), findsOneWidget);
  });

  testWidgets('a score window only opens setlists: it saves nothing', (
    tester,
  ) async {
    WindowMode.scoreWindow = true;
    addTearDown(() => WindowMode.scoreWindow = false);
    await _pump(tester);
    expect(find.byTooltip('Select'), findsNothing);
    expect(find.text('New setlist'), findsNothing);
    await tester.longPress(
      find.text(Library.shared.visibleSetlists.first.name),
    );
    await tester.pumpAndSettle();
    expect(find.byType(SelectCheck), findsNothing);
    expect(find.text('Open'), findsOneWidget);
  });

  testWidgets('search ignores accents', (tester) async {
    Library.shared.saveSetlist(
      const Setlist(id: 'new', name: 'Fête', meta: '', scoreIds: []),
    );
    await _pump(tester);
    await _tap(tester, find.byTooltip('Search'));
    await tester.enterText(find.byType(TextField), 'fete');
    await tester.pumpAndSettle();
    expect(find.text('Fête'), findsOneWidget);
  });

  testWidgets('the Select icon starts select mode; Cancel leaves it', (
    tester,
  ) async {
    await _pump(tester);
    await _tap(tester, find.byTooltip('Select'));
    expect(find.byType(SelectCheck), findsWidgets);
    expect(find.text('0 selected'), findsOneWidget);
    await _tap(tester, find.text('Select all'));
    expect(
      find.text('${Library.shared.visibleSetlists.length} selected'),
      findsOneWidget,
    );
    await _tap(tester, find.text('Cancel'));
    expect(find.byType(SelectCheck), findsNothing);
  });
}
