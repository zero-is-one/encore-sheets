import 'dart:io';

import 'package:encore_sheets/core/sample_data/sample_library.dart';
import 'package:encore_sheets/core/storage/app_storage.dart';
import 'package:encore_sheets/core/widgets/kept_popover.dart';
import 'package:encore_sheets/features/reader/browse/score_info_line.dart';
import 'package:encore_sheets/features/reader/browse/score_list_row.dart';
import 'package:encore_sheets/features/reader/setlist_dropdown/setlist_dropdown.dart';
import 'package:encore_sheets/features/reader/setlist_dropdown/setlist_dropdown_bars.dart';
import 'package:encore_sheets/features/reader/widgets/score_dropdown.dart';
import 'package:encore_sheets/features/reader/widgets/setlist_progress_bar.dart';
import 'package:encore_sheets/features/reader/widgets/title_menu_parts.dart';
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
  final addedTo = <Setlist>[];
  final shared = <Setlist>[];
  final tabs = <Object>[];
  var dismissed = 0;
}

Future<_Calls> _pump(
  WidgetTester tester, {
  int slot = 1,
  Setlist? setlist,
  double width = 1000,
  bool shown = true,
  int opens = 1,
}) async {
  tester.view.physicalSize = Size(width, 900);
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
              child: KeptPopover(
                shown: shown,
                opens: opens,
                child: SetlistDropdown(
                  setlist: setlist ?? _setlist,
                  slot: slot,
                  top: 0,
                  onPickPiece: calls.picked.add,
                  onEditScore: (_) {},
                  onEditSetlist: calls.editedSetlists.add,
                  onAddScores: calls.addedTo.add,
                  onShareSetlist: calls.shared.add,
                  onNewTab: calls.tabs.add,
                  onNewSetlistTab: calls.tabs.add,
                  onEdited: calls.edited.add,
                  onDismiss: () => calls.dismissed++,
                ),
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

/// Switches to a view by its tab. The score's page preview may still be
/// loading: no settling.
Future<void> _show(WidgetTester tester, String tab) async {
  await tester.tap(
    find.descendant(of: find.byType(TitleMenuTabs), matching: find.text(tab)),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
}

Finder _button(String semanticLabel) => find.byWidgetPredicate(
  (w) => w is Semantics && w.properties.label == semanticLabel,
);

List<int> get _saved => Library.shared.setlistById(_setlist.id)!.scoreIds;

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);
  setUp(() => Library.shared = Library.sample());

  testWidgets('heads the list with the Setlist and Score tabs and Edit', (
    tester,
  ) async {
    final calls = await _pump(tester);
    // The setlist's name is in the top bar, right above.
    expect(find.textContaining(_setlist.name), findsNothing);
    expect(find.byType(TitleMenuTabs), findsOneWidget);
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

  testWidgets('search takes words in any order', (tester) async {
    await _pump(tester);
    await _tap(tester, find.byTooltip('Search'));
    await tester.enterText(find.byType(TextField), 'no 2 nocturne');
    await tester.pumpAndSettle();
    expect(find.text('Nocturne Op. 9 No. 2'), findsOneWidget);
    expect(find.text('Für Elise'), findsNothing);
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

  testWidgets('Undo goes once the setlist changes again', (tester) async {
    await _pump(tester);
    await _tap(tester, find.byTooltip('Select'));
    await _tap(tester, find.text('Prelude in C Major'));
    await _tap(tester, find.text('Remove'));
    // Another setlist doesn't count.
    final other = Library.shared.setlists.last;
    Library.shared.saveSetlist(other);
    await tester.pump();
    expect(find.text('Undo'), findsOneWidget);
    final now = Library.shared.setlistById(_setlist.id)!;
    Library.shared.saveSetlist(now.copyWith(scoreIds: [...now.scoreIds, 6]));
    await tester.pump();
    expect(find.text('Undo'), findsNothing);
    expect(_saved, [1, 3, 5, 4, 6]);
    await tester.pumpAndSettle();
  });

  testWidgets('Undo keeps the same pieces selected', (tester) async {
    await _pump(tester);
    await _tap(tester, find.byTooltip('Select'));
    await _tap(tester, find.text('Prelude in C Major'));
    await _tap(tester, find.text('Remove'));
    await _tap(tester, find.text('Nocturne Op. 9 No. 2'));
    await _tap(tester, find.text('Undo'));
    expect(_saved, _setlist.scoreIds);
    final checked = [
      for (final r in tester.widgetList<ScoreListRow>(
        find.byType(ScoreListRow),
      ))
        if (r.selected ?? false) r.score.title,
    ];
    expect(checked, ['Nocturne Op. 9 No. 2']);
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

  testWidgets('moving on after a reorder marks the piece now read', (
    tester,
  ) async {
    await _pump(tester);
    await _tap(tester, find.byTooltip('Select'));
    await _tap(tester, find.text('Nocturne Op. 9 No. 2'));
    await _tap(tester, find.text('Move to…'));
    await _tap(tester, find.text('Play next'));
    // The reader turns to its next piece, still by the order it opened
    // with.
    await _pump(tester, slot: 2);
    final open = tester.widget<ScoreListRow>(
      find.ancestor(of: find.text('OPEN'), matching: find.byType(ScoreListRow)),
    );
    expect(open.score.title, 'Gymnopédie No. 1');
  });

  testWidgets('the piece read is marked after one before it was removed', (
    tester,
  ) async {
    await _pump(tester, slot: 0);
    // Shut meanwhile: the reader goes on to the second piece, the first is
    // taken out elsewhere, and the reader takes that in.
    final now = Library.shared.saveSetlist(
      _setlist.copyWith(scoreIds: _setlist.scoreIds.sublist(1)),
    );
    await _pump(tester, slot: 0, setlist: now);
    final open = tester.widget<ScoreListRow>(
      find.ancestor(of: find.text('OPEN'), matching: find.byType(ScoreListRow)),
    );
    expect(open.score.title, 'Minuet in G Major');
    expect(find.text('Next: Gymnopédie No. 1'), findsOneWidget);
  });

  testWidgets('shut, it says nothing of a change made elsewhere', (
    tester,
  ) async {
    final reversed = _setlist.scoreIds.reversed.toList();
    var calls = await _pump(tester);
    Library.shared.saveSetlist(_setlist.copyWith(scoreIds: reversed));
    expect(calls.edited, [3]);
    calls = await _pump(tester, shown: false);
    Library.shared.saveSetlist(
      _setlist.copyWith(scoreIds: [...reversed, reversed.first]),
    );
    expect(calls.edited, isEmpty);
  });

  testWidgets('select mode shows a grip on every piece', (tester) async {
    await _pump(tester);
    await _tap(tester, find.byTooltip('Select'));
    expect(find.byTooltip('Drag to reorder'), findsNWidgets(5));
  });

  testWidgets('each piece says what its details say', (tester) async {
    final lib = Library.shared;
    lib.update(
      lib
          .byId(_setlist.scoreIds[1])
          .copyWith(
            title: 'Angeline Baker',
            composer: 'Paul Lizotte',
            keySignature: 'G major',
            seconds: 150,
            rating: 4,
            difficulty: 2,
          ),
    );
    await _pump(tester);
    expect(find.byType(ScoreInfoLine), findsNWidgets(5));
    final row = find.ancestor(
      of: find.text('OPEN'),
      matching: find.byType(ScoreListRow),
    );
    for (final text in ['G major', '2:30', '4']) {
      expect(find.descendant(of: row, matching: find.text(text)), findsOne);
    }
    final title = find.descendant(
      of: row,
      matching: find.text('Angeline Baker'),
    );
    final composer = find.descendant(
      of: row,
      matching: find.text('Paul Lizotte'),
    );
    expect(tester.getTopLeft(composer).dx, tester.getTopLeft(title).dx);
    expect(
      tester.getTopLeft(composer).dy,
      greaterThanOrEqualTo(tester.getBottomLeft(title).dy),
    );
    expect(_button('4 stars of 5'), findsOneWidget);
    expect(_button('Difficulty 2 of 5'), findsOneWidget);
  });

  testWidgets('Share setlist shares the whole setlist', (tester) async {
    final calls = await _pump(tester);
    await _tap(tester, find.byTooltip('Share setlist'));
    expect(calls.shared.single.id, _setlist.id);
  });

  testWidgets("the setlist's ⋯ acts on the setlist", (tester) async {
    final calls = await _pump(tester);
    final more = find.byTooltip('More for this setlist');
    await _tap(tester, more);
    await _tap(tester, find.text('Add scores'));
    expect(calls.addedTo.single.id, _setlist.id);

    await _tap(tester, more);
    // No windows here, so no item for them.
    expect(find.text('Open setlist in window'), findsNothing);
    await _tap(tester, find.text('Open setlist in tab'));
    expect((calls.tabs.single as Setlist).id, _setlist.id);

    await _tap(tester, more);
    await _tap(tester, find.text('Duplicate setlist'));
    expect(calls.editedSetlists.single.name, '${_setlist.name} copy');

    await _tap(tester, more);
    await _tap(tester, find.text('Delete setlist'));
    expect(Library.shared.setlistById(_setlist.id), isNull);
    expect(calls.dismissed, 1);
    await _tap(tester, find.text('Undo'));
    expect(Library.shared.setlistById(_setlist.id), isNotNull);
  });

  testWidgets('a deleted setlist stays deleted while it is read', (
    tester,
  ) async {
    await _pump(tester);
    final row = find.ancestor(
      of: find.text('Für Elise'),
      matching: find.byType(ScoreListRow),
    );
    // Deleted in select mode, as by a sync.
    await _tap(tester, find.byTooltip('Select'));
    await _tap(tester, find.text('Für Elise'));
    expect(find.text('Remove'), findsOneWidget);
    Library.shared.deleteSetlists([_setlist.id]);
    await tester.pumpAndSettle();
    expect(find.text('Remove'), findsNothing);
    expect(find.byTooltip('Select'), findsNothing);
    // Nor can it be edited, which would save it.
    expect(find.byTooltip('Edit setlist'), findsNothing);
    await _tap(tester, find.byTooltip('More for this setlist'));
    expect(find.text('Duplicate setlist'), findsOneWidget);
    expect(find.text('Add scores'), findsNothing);
    // A tap beside the menu closes it.
    await tester.tapAt(tester.getBottomLeft(row) + const Offset(10, -10));
    await tester.pumpAndSettle();
    expect(find.text('Duplicate setlist'), findsNothing);
    await tester.longPress(row);
    await tester.pumpAndSettle();
    expect(find.text('Remove'), findsNothing);

    // Not settled: the menu's page preview shows a spinner.
    await tester.tap(
      find.descendant(of: row, matching: find.byTooltip('More')),
    );
    await tester.pump();
    expect(find.text('Remove from setlist'), findsNothing);
    expect(find.text('Select multiple'), findsNothing);
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    final piece = _setlist.scoreIds[3];
    expect(Library.shared.isTrashed(piece), isTrue);
    expect(Library.shared.setlistById(_setlist.id), isNull);
    await _tap(tester, find.text('Undo'));
    expect(Library.shared.isTrashed(piece), isFalse);
    expect(Library.shared.setlistById(_setlist.id), isNull);
  });

  testWidgets("a row's ⋯ is the score's menu", (tester) async {
    final calls = await _pump(tester);
    final row = find.ancestor(
      of: find.text('Für Elise'),
      matching: find.byType(ScoreListRow),
    );
    // Not settled: the menu's page preview shows a spinner.
    await tester.tap(
      find.descendant(of: row, matching: find.byTooltip('More')),
    );
    await tester.pump();
    for (final item in ['Edit details', 'Duplicate', 'Remove from setlist']) {
      expect(find.text(item), findsOneWidget);
    }
    expect(find.text('Delete'), findsOneWidget);
    await tester.tap(find.text('Open in tab'));
    expect((calls.tabs.single as Score).title, 'Für Elise');
  });

  testWidgets(
    'the score being read can be removed and deleted, on any row of it',
    (tester) async {
      final ids = _setlist.scoreIds;
      final twice = _setlist.copyWith(scoreIds: [ids[0], ids[1], ids[0]]);
      Library.shared.saveSetlist(twice);
      await _pump(tester, slot: 0, setlist: twice);
      await tester.tap(
        find.descendant(
          of: find.byType(ScoreListRow).at(2),
          matching: find.byTooltip('More'),
        ),
      );
      await tester.pump();
      expect(find.text('Duplicate'), findsOneWidget);
      expect(find.text('Remove from setlist'), findsOneWidget);
      expect(find.text('Delete'), findsOneWidget);
    },
  );

  testWidgets('Next passes over a piece whose PDF is missing', (tester) async {
    late Directory dir;
    await tester.runAsync(() async {
      dir = await Directory.systemTemp.createTemp('setlist_dropdown_test');
      await AppStorage.init(dir: dir);
    });
    addTearDown(() {
      AppStorage.reset();
      dir.deleteSync(recursive: true);
    });
    final library = Library.shared;
    library.update(
      library.byId(_setlist.scoreIds[2]).copyWith(file: 'scores/gone.pdf'),
    );
    final calls = await _pump(tester);
    await _tap(tester, _button('Next piece'));
    expect(calls.picked, [3]);
    // Its own row still opens it, to say so.
    await _tap(tester, find.text('Gymnopédie No. 1'));
    expect(calls.picked, [3, 2]);
  });

  testWidgets('a long setlist opens on the piece being read', (tester) async {
    final long = Library.shared.saveSetlist(
      _setlist.copyWith(
        scoreIds: [for (var i = 0; i < 84; i++) _setlist.scoreIds[i % 5]],
      ),
    );
    await _pump(tester, setlist: long, slot: 60);
    final open = tester.getCenter(find.text('OPEN')).dy;
    // Near the middle of the list, between the heading and the bar.
    expect(open, inInclusiveRange(350, 560));
    expect(find.text('61'), findsOneWidget);
    expect(find.text('1'), findsNothing);
  });

  testWidgets('Score shows the open score in the same place', (tester) async {
    final calls = await _pump(tester);
    final setlistTab = tester.getRect(find.text('Setlist'));
    final scoreTab = tester.getRect(find.text('Score'));
    await _show(tester, 'Score');
    expect(find.byType(ScoreDropdown), findsOneWidget);
    expect(find.text('Edit details'), findsOneWidget);
    expect(find.text('Für Elise'), findsNothing);
    expect(find.byType(SetlistStepBar), findsNothing);
    expect(tester.getCenter(find.text('Setlist')).dy, setlistTab.center.dy);
    expect(tester.getRect(find.text('Setlist')).left, setlistTab.left);
    expect(tester.getCenter(find.text('Score')).dy, scoreTab.center.dy);
    await _show(tester, 'Setlist');
    expect(find.byType(ScoreDropdown), findsNothing);
    expect(find.text('Für Elise'), findsOneWidget);
    expect(calls.dismissed, 0);
  });

  testWidgets('the setlist stays as it was while the score shows', (
    tester,
  ) async {
    await _pump(tester);
    await _tap(tester, find.byTooltip('Search'));
    await tester.enterText(find.byType(TextField), 'elise');
    await tester.pumpAndSettle();
    await _show(tester, 'Score');
    await _show(tester, 'Setlist');
    expect(find.text('Für Elise'), findsOneWidget);
    expect(find.text('Nocturne Op. 9 No. 2'), findsNothing);
  });

  testWidgets('opened again, it shows the setlist', (tester) async {
    await _pump(tester);
    await _show(tester, 'Score');
    await _pump(tester, shown: false);
    await _pump(tester, opens: 2);
    expect(find.byType(ScoreDropdown), findsNothing);
    expect(find.text('Für Elise'), findsOneWidget);
  });

  testWidgets('Remove from setlist in the Score view takes out the open '
      'piece', (tester) async {
    await _pump(tester);
    await _show(tester, 'Score');
    await tester.tap(find.text('Remove from setlist'));
    await tester.pump();
    expect(_saved, [..._setlist.scoreIds]..removeAt(1));
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 8));
  });

  testWidgets('the progress is on the bottom bar, not while searching', (
    tester,
  ) async {
    await _pump(tester);
    expect(
      find.descendant(
        of: find.byType(SetlistStepBar),
        matching: find.byType(SetlistProgressBar),
      ),
      findsOneWidget,
    );
    await _tap(tester, find.byTooltip('Search'));
    await tester.enterText(find.byType(TextField), 'elise');
    await tester.pumpAndSettle();
    expect(find.byType(SetlistProgressBar), findsNothing);
  });

  testWidgets('select mode puts the tabs away', (tester) async {
    await _pump(tester);
    await tester.longPress(find.text('Für Elise'));
    await tester.pumpAndSettle();
    expect(find.text('1 selected'), findsOneWidget);
    expect(find.byType(TitleMenuTabs), findsNothing);
  });

  testWidgets('on a phone the setlist keeps its name under the tabs', (
    tester,
  ) async {
    await _pump(tester, width: 360);
    expect(find.textContaining(_setlist.name), findsOneWidget);
    expect(
      tester.getRect(find.byType(TitleMenuTabs)).bottom,
      lessThanOrEqualTo(tester.getRect(find.byTooltip('Edit setlist')).top),
    );
  });

  for (final width in [360.0, 744.0, 1400.0]) {
    testWidgets('fits a screen ${width.toInt()} wide', (tester) async {
      await _pump(tester, width: width);
      expect(tester.takeException(), isNull);
      expect(find.byTooltip('Share setlist'), findsOneWidget);
      await _show(tester, 'Score');
      expect(tester.takeException(), isNull);
      expect(find.text('Edit details'), findsOneWidget);
    });
  }
}
