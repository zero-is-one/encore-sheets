import 'package:encore_sheets/core/sample_data/sample_library.dart';
import 'package:encore_sheets/features/reader/browse/score_list_row.dart';
import 'package:encore_sheets/features/reader/setlist_dropdown/setlist_dropdown.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../../../helpers/localized_app.dart';

// Spring Recital 2025: Prelude in C, Minuet in G, Gymnopédie No. 1,
// Für Elise, Nocturne Op. 9 No. 2.
final _setlist = sampleSetlists.first;

/// What the dropdown asked the reader to do.
class _Calls {
  final picked = <int>[];
  final edited = <int>[];
  final editedSetlists = <Setlist>[];
}

Future<_Calls> _pump(WidgetTester tester, {int slot = 1}) async {
  tester.view.physicalSize = const Size(1000, 900);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final calls = _Calls();
  await tester.pumpWidget(
    LocalizedApp(
      home: Scaffold(
        body: Stack(
          children: [
            Positioned(
              left: 0,
              right: 0,
              top: 0,
              child: SetlistDropdown(
                setlist: _setlist,
                slot: slot,
                top: 0,
                onPickPiece: calls.picked.add,
                onEditScore: (_) {},
                onEditSetlist: calls.editedSetlists.add,
                onEdited: calls.edited.add,
                onDismiss: () {},
              ),
            ),
          ],
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return calls;
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Finder _button(String semanticLabel) => find.byWidgetPredicate(
  (w) => w is Semantics && w.properties.label == semanticLabel,
);

List<int> get _saved => Library.shared.setlistById(_setlist.id)!.scoreIds;

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);
  setUp(() => Library.shared = Library.sample());

  testWidgets('heads the list with the setlist, its count and Edit', (
    tester,
  ) async {
    final calls = await _pump(tester);
    expect(find.textContaining(_setlist.name), findsOneWidget);
    expect(find.text('New tab'), findsNothing);
    await _tap(tester, find.byTooltip('Edit setlist'));
    expect(calls.editedSetlists.single.id, _setlist.id);
  });

  testWidgets('marks the open piece, with a ⋯ menu like the rest', (
    tester,
  ) async {
    await _pump(tester);
    expect(find.text('OPEN'), findsOneWidget);
    expect(find.byTooltip('Edit details'), findsNothing);
    final open = find.ancestor(
      of: find.text('OPEN'),
      matching: find.byType(ScoreListRow),
    );
    expect(
      find.descendant(of: open, matching: find.byTooltip('More')),
      findsOneWidget,
    );
  });

  testWidgets('Next names the next piece and opens it', (tester) async {
    final calls = await _pump(tester);
    expect(find.text('Next: Gymnopédie No. 1'), findsOneWidget);
    await _tap(tester, _button('Next piece'));
    expect(calls.picked, [2]);
  });

  testWidgets('tapping a piece opens it', (tester) async {
    final calls = await _pump(tester);
    await _tap(tester, find.text('Für Elise'));
    expect(calls.picked, [3]);
  });

  testWidgets('search narrows the pieces', (tester) async {
    await _pump(tester);
    await _tap(tester, find.byTooltip('Search'));
    await tester.enterText(find.byType(TextField), 'elise');
    await tester.pumpAndSettle();
    expect(find.text('Für Elise'), findsOneWidget);
    expect(find.text('Nocturne Op. 9 No. 2'), findsNothing);
  });

  testWidgets('Remove takes selected pieces out of the setlist', (
    tester,
  ) async {
    final calls = await _pump(tester);
    await _tap(tester, find.byTooltip('Select'));
    await _tap(tester, find.text('Prelude in C Major'));
    await _tap(tester, find.text('Remove'));
    expect(_saved, [1, 3, 5, 4]);
    // The open piece (Minuet) moved up to the first slot.
    expect(calls.edited.last, 0);
    expect(find.text('Removed 1 piece'), findsOneWidget);
    // Let the Undo toast time out.
    await tester.pump(const Duration(seconds: 8));
    await tester.pumpAndSettle();
  });

  testWidgets('Move to › Play next puts pieces after the open one', (
    tester,
  ) async {
    final calls = await _pump(tester);
    await _tap(tester, find.byTooltip('Select'));
    await _tap(tester, find.text('Nocturne Op. 9 No. 2'));
    await _tap(tester, find.text('Move to…'));
    await _tap(tester, find.text('Play next'));
    expect(_saved, [2, 1, 4, 3, 5]);
    expect(calls.edited.last, 1);
  });

  testWidgets('select mode shows a grip on every piece', (tester) async {
    await _pump(tester);
    await _tap(tester, find.byTooltip('Select'));
    expect(find.byTooltip('Drag to reorder'), findsNWidgets(5));
  });
}
