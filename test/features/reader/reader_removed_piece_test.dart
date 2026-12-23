import 'package:encore_sheets/core/sample_data/sample_library.dart';
import 'package:encore_sheets/features/reader/score_view/score_view.dart';
import 'package:encore_sheets/features/reader/tabs/reader_tabs.dart';
import 'package:encore_sheets/features/reader/widgets/reader_popover_layer.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'reader_turns_helpers.dart';

/// Scores taken out of the setlist being read, from outside the title
/// dropdown (a score's details, "Add to setlist"): the reader goes on in
/// the order as saved, without leaving the page.
void main() {
  late List<Score> scores;

  int showing(WidgetTester tester) => tester
      .widget<ReaderPopoverLayer>(find.byType(ReaderPopoverLayer))
      .at
      .score
      .id;

  Future<void> open(WidgetTester tester, {int slot = 0}) async {
    Library.shared = Library.sample();
    addTearDown(() => Library.shared = Library.sample());
    scores = sampleScores.take(3).toList();
    for (final s in scores) {
      openPdf(s, FakePdf(2));
    }
    Library.shared.saveSetlist(
      Setlist(
        id: 'turns',
        name: 'Turns',
        meta: '',
        scoreIds: [for (final s in scores) s.id],
      ),
    );
    await pumpReader(
      tester,
      scores,
      slot: slot,
      display: (o) => o
        ..twoUp = false
        ..halfTurns = false,
    );
  }

  Future<void> press(WidgetTester tester, LogicalKeyboardKey key) async {
    await tester.sendKeyEvent(key);
    await settleReader(tester);
  }

  Future<void> next(WidgetTester tester) =>
      press(tester, LogicalKeyboardKey.pageDown);

  testWidgets('another piece: turns pass over it, the page stays', (
    tester,
  ) async {
    await open(tester);
    await next(tester);
    final state = tester.state(find.byType(ScoreView));
    Library.shared.removeFromSetlist('turns', scores[1].id);
    await settleReader(tester);
    expect(tester.state(find.byType(ScoreView)), same(state));
    expect(showing(tester), scores[0].id);
    expect(readerView(tester).page, 1);
    await next(tester);
    expect(showing(tester), scores[2].id);
    expect(Library.shared.activePosition, 2);
    await closeReader(tester);
  });

  testWidgets('the open piece: it stays until turned past, then is gone', (
    tester,
  ) async {
    await open(tester, slot: 1);
    Library.shared.removeFromSetlist('turns', scores[1].id);
    await settleReader(tester);
    expect(showing(tester), scores[1].id);
    await next(tester);
    expect(showing(tester), scores[1].id);
    expect(readerView(tester).page, 1);
    await next(tester);
    expect(showing(tester), scores[2].id);
    // Second of the two left, in the library and in its tab.
    expect(Library.shared.activePosition, 2);
    expect(ReaderTabs.shared.current!.slot, 1);
    await press(tester, LogicalKeyboardKey.pageUp);
    expect(showing(tester), scores[0].id);
    await closeReader(tester);
  });

  testWidgets('the open piece, put back: the setlist is as it was', (
    tester,
  ) async {
    await open(tester, slot: 1);
    final before = Library.shared.setlistById('turns')!;
    Library.shared.removeFromSetlist('turns', scores[1].id);
    await settleReader(tester);
    Library.shared.saveSetlist(before);
    await settleReader(tester);
    await next(tester);
    await next(tester);
    expect(showing(tester), scores[2].id);
    expect(Library.shared.activePosition, 3);
    await press(tester, LogicalKeyboardKey.pageUp);
    expect(showing(tester), scores[1].id);
    await closeReader(tester);
  });

  testWidgets('the only piece left: its pages still turn', (tester) async {
    await open(tester, slot: 1);
    for (final s in scores) {
      Library.shared.removeFromSetlist('turns', s.id);
    }
    await settleReader(tester);
    await next(tester);
    await next(tester);
    expect(showing(tester), scores[1].id);
    expect(readerView(tester).page, 1);
    expect(tester.takeException(), isNull);
    await closeReader(tester);
  });
}
