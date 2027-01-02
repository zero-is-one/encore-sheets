import 'package:encore_sheets/core/sample_data/sample_library.dart';
import 'package:encore_sheets/features/reader/browse/score_list_row.dart';
import 'package:encore_sheets/features/reader/browse/scores_popover.dart';
import 'package:encore_sheets/features/reader/browse/select_check.dart';
import 'package:encore_sheets/features/reader/browse/setlists_popover.dart';
import 'package:encore_sheets/features/reader/setlist_dropdown/setlist_dropdown.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../../../helpers/localized_app.dart';

Future<void> _pump(
  WidgetTester tester,
  Widget popover, {
  double height = 1400,
  bool select = true,
}) async {
  tester.view.physicalSize = Size(1200, height);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(LocalizedApp(home: Scaffold(body: popover)));
  await tester.pumpAndSettle();
  if (!select) return;
  await tester.tap(find.byTooltip('Select'));
  await tester.pumpAndSettle();
}

Widget _scores() => ScoresPopover(
  current: sampleScores.first,
  top: 0,
  onDismiss: () {},
  onEditMetadata: (_) {},
);

Offset _check(WidgetTester tester, int i) =>
    tester.getCenter(find.byType(SelectCheck).at(i));

Offset _title(WidgetTester tester, int i) =>
    tester.getCenter(find.byType(ScoreListRow).at(i));

Future<void> _moveTo(
  WidgetTester tester,
  TestGesture gesture,
  Offset from,
  Offset to,
) async {
  for (var i = 1; i <= 4; i++) {
    await gesture.moveTo(Offset.lerp(from, to, i / 4)!);
    await tester.pump();
  }
}

/// The header says how many, and so does the bar once there are some.
void _expectSelected(int n) => expect(find.text('$n selected'), findsWidgets);

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);
  setUp(() => Library.shared = Library.sample());

  testWidgets('dragging down the checkboxes selects; back takes off', (
    tester,
  ) async {
    await _pump(tester, _scores());
    final (a, b, c) = (_check(tester, 0), _check(tester, 3), _check(tester, 1));
    final g = await tester.startGesture(a);
    await _moveTo(tester, g, a, b);
    _expectSelected(4);
    await _moveTo(tester, g, b, c);
    _expectSelected(2);
    await g.up();
    await tester.pumpAndSettle();
    _expectSelected(2);

    // From a selected row, it takes off.
    final off = await tester.startGesture(c);
    await _moveTo(tester, off, c, a);
    await off.up();
    await tester.pumpAndSettle();
    _expectSelected(0);
  });

  testWidgets('by touch the rest of the row scrolls, or selects once held', (
    tester,
  ) async {
    await _pump(tester, _scores());
    final (a, b) = (_title(tester, 1), _title(tester, 3));
    final scroll = await tester.startGesture(b);
    await _moveTo(tester, scroll, b, a);
    await scroll.up();
    await tester.pumpAndSettle();
    _expectSelected(0);

    final from = _title(tester, 1);
    final to = _title(tester, 3);
    final hold = await tester.startGesture(from);
    await tester.pump(kLongPressTimeout + const Duration(milliseconds: 50));
    _expectSelected(1);
    await _moveTo(tester, hold, from, to);
    await hold.up();
    await tester.pumpAndSettle();
    _expectSelected(3);
  });

  testWidgets('a mouse selects from anywhere on a row', (tester) async {
    await _pump(tester, _scores());
    final (a, b) = (_title(tester, 0), _title(tester, 2));
    final g = await tester.startGesture(a, kind: PointerDeviceKind.mouse);
    await _moveTo(tester, g, a, b);
    await g.up();
    await tester.pumpAndSettle();
    _expectSelected(3);
  });

  testWidgets('held at the bottom, the list scrolls on to its end', (
    tester,
  ) async {
    await _pump(tester, _scores(), height: 500);
    final a = _check(tester, 0);
    final g = await tester.startGesture(a);
    await _moveTo(tester, g, a, Offset(a.dx, 478));
    for (var i = 0; i < 600; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    await g.up();
    await tester.pumpAndSettle();
    _expectSelected(Library.shared.visibleScores.length);
    expect(tester.takeException(), isNull);
  });

  testWidgets('leaving select mode or a change elsewhere ends the drag', (
    tester,
  ) async {
    await _pump(tester, _scores());
    final (a, b) = (_check(tester, 0), _check(tester, 3));
    final g = await tester.startGesture(a);
    await _moveTo(tester, g, a, _check(tester, 1));
    _expectSelected(2);
    await tester.tap(find.text('Select all'), pointer: 9);
    await tester.pumpAndSettle();
    await _moveTo(tester, g, a, b);
    _expectSelected(Library.shared.visibleScores.length);
    await g.up();
    await tester.pumpAndSettle();
  });

  testWidgets('holding a row starts select mode and goes on selecting', (
    tester,
  ) async {
    for (final kind in [PointerDeviceKind.touch, PointerDeviceKind.mouse]) {
      await tester.pumpWidget(const SizedBox());
      await _pump(tester, _scores(), select: false);
      final (a, b) = (_title(tester, 1), _title(tester, 3));
      final g = await tester.startGesture(a, kind: kind);
      await tester.pump(kLongPressTimeout + const Duration(milliseconds: 50));
      await tester.pumpAndSettle();
      _expectSelected(1);
      // Not quite still: just the one held.
      await g.moveBy(const Offset(0, 5));
      await tester.pump();
      _expectSelected(1);
      await _moveTo(tester, g, a, b);
      await g.up();
      await tester.pumpAndSettle();
      _expectSelected(3);
    }
  });

  testWidgets('without holding, a drag outside select mode scrolls', (
    tester,
  ) async {
    await _pump(tester, _scores(), height: 500, select: false);
    final (a, b) = (_title(tester, 3), _title(tester, 0));
    final g = await tester.startGesture(a);
    await _moveTo(tester, g, a, b);
    await g.up();
    await tester.pumpAndSettle();
    expect(find.byType(SelectCheck), findsNothing);
    final list = tester.state<ScrollableState>(find.byType(Scrollable).first);
    expect(list.position.pixels, greaterThan(0));
  });

  testWidgets('works in Setlists', (tester) async {
    await _pump(
      tester,
      SetlistsPopover(setlist: null, top: 0, onDismiss: () {}),
    );
    final (a, b) = (_check(tester, 0), _check(tester, 1));
    final g = await tester.startGesture(a);
    await _moveTo(tester, g, a, b);
    await g.up();
    await tester.pumpAndSettle();
    _expectSelected(2);
  });

  testWidgets('works in a setlist, whose grips still reorder', (tester) async {
    final setlist = sampleSetlists.first;
    await _pump(
      tester,
      SetlistDropdown(
        setlist: setlist,
        slot: 1,
        top: 0,
        onPickPiece: (_) {},
        onEditScore: (_) {},
        onEditSetlist: (_) {},
        onAddScores: (_) {},
        onShareSetlist: (_) {},
        onEdited: (_) {},
        onDismiss: () {},
      ),
    );
    final (a, b) = (_check(tester, 0), _check(tester, 2));
    final g = await tester.startGesture(a);
    await _moveTo(tester, g, a, b);
    await g.up();
    await tester.pumpAndSettle();
    _expectSelected(3);

    final grip = a - const Offset(30, 0);
    final move = await tester.startGesture(grip);
    await _moveTo(tester, move, grip, b - const Offset(30, 0));
    await move.up();
    await tester.pumpAndSettle();
    _expectSelected(3);
    expect(
      Library.shared.setlistById(setlist.id)!.scoreIds,
      isNot(setlist.scoreIds),
    );
  });
}
