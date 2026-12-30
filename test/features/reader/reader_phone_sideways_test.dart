import 'package:encore_sheets/core/sample_data/sample_library.dart';
import 'package:encore_sheets/features/reader/browse/scores_popover.dart';
import 'package:encore_sheets/features/reader/practice/piano/piano_controller.dart';
import 'package:encore_sheets/features/reader/practice/piano/piano_dock.dart';
import 'package:encore_sheets/features/reader/practice/practice_popover.dart';
import 'package:encore_sheets/features/reader/reader_models.dart';
import 'package:encore_sheets/features/reader/score_view/score_view.dart';
import 'package:encore_sheets/features/reader/widgets/autoscroll_button.dart';
import 'package:encore_sheets/features/reader/widgets/autoscroll_transport.dart';
import 'package:encore_sheets/features/reader/widgets/pinned_tools_grid.dart';
import 'package:encore_sheets/features/reader/widgets/reader_tools_menu.dart';
import 'package:encore_sheets/features/reader/widgets/reader_top_bar.dart';
import 'package:encore_sheets/features/reader/widgets/seek_bar.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'reader_turns_helpers.dart';

/// The reader on a phone held sideways, where there's little height.
void main() {
  setUp(() {
    Library.shared = Library.sample();
    // These tests take longer than the bars stay.
    ReaderPrefs.shared.autoHide = false;
  });
  tearDown(() => ReaderPrefs.shared.autoHide = true);

  Future<void> pump(WidgetTester tester, Size size) async {
    // The test font's wide glyphs overflow narrow rows.
    final onError = FlutterError.onError;
    FlutterError.onError = (d) {
      if (!'$d'.contains('on the right')) onError?.call(d);
    };
    addTearDown(() => FlutterError.onError = onError);
    final scores = [sampleScores[0], sampleScores[1]];
    for (final s in scores) {
      openPdf(s, FakePdf(3));
    }
    await pumpReader(tester, scores);
    tester.view.physicalSize = size;
    await settleReader(tester);
  }

  void open(WidgetTester tester, ReaderPop pop) =>
      tester.widget<ReaderTopBar>(find.byType(ReaderTopBar)).onPop(pop);

  testWidgets('the Tools menu shows every tool at once', (tester) async {
    await pump(tester, const Size(740, 360));
    open(tester, ReaderPop.tools);
    await settleReader(tester);
    final menu = find.byType(ReaderToolsMenu);
    for (final name in [
      'Find in score',
      'Buttons & Links',
      'Ensemble',
      'Logbook',
      'Trash',
      'Settings',
    ]) {
      final row = find.descendant(of: menu, matching: find.text(name));
      expect(row.hitTestable(), findsOneWidget, reason: name);
    }
    expect(find.byType(PinnedToolsGrid), findsNothing);

    tester.view.physicalSize = const Size(1024, 768);
    await settleReader(tester);
    expect(tester.getSize(menu).width, ReaderToolsMenu.width);
    expect(find.byType(PinnedToolsGrid), findsOneWidget);
    await closeReader(tester);
  });

  for (final size in [const Size(740, 360), const Size(640, 320)]) {
    testWidgets('the play card stays under the top bar: $size', (tester) async {
      await pump(tester, size);
      await tester.tap(find.byType(AutoscrollButton));
      await settleReader(tester);
      final card = tester.getRect(find.byType(AutoscrollTransport));
      final bar = tester.getRect(find.byType(ReaderTopBar));
      expect(card.top, greaterThanOrEqualTo(bar.bottom));
      expect(
        card.bottom,
        lessThanOrEqualTo(tester.getRect(find.byType(SeekBar)).top),
      );
      final lock = find.text('Lock the page');
      await tester.ensureVisible(lock);
      await settleReader(tester);
      expect(lock.hitTestable(), findsOneWidget);
      // Beside the card the page still takes taps.
      final hit = tester.hitTestOnBinding(Offset(12, card.center.dy));
      final page = tester.renderObject(find.byType(ScoreView));
      expect(hit.path.any((e) => e.target == page), isTrue);
      await closeReader(tester);
    });
  }

  testWidgets('an open menu goes over the piano, and back', (tester) async {
    await pump(tester, const Size(740, 360));
    PianoController.shared.show();
    addTearDown(PianoController.shared.close);
    await settleReader(tester);
    final dock = tester.getRect(find.byType(PianoDock));
    open(tester, ReaderPop.scores);
    await settleReader(tester);
    final scores = find.byType(ScoresPopover);
    final state = tester.state(scores);
    expect(tester.getRect(find.byType(PianoDock)), dock);
    expect(tester.getRect(scores).bottom, greaterThan(dock.top + 60));
    // Over the piano, taps are the menu's.
    final hit = tester.hitTestOnBinding(Offset(100, dock.top + 40));
    final box = tester.renderObject(scores);
    expect(hit.path.any((e) => e.target == box), isTrue);

    // A tap beside it shuts it; it's kept as it was.
    await tester.tapAt(const Offset(735, 340));
    await settleReader(tester);
    expect(scores.hitTestable(), findsNothing);
    open(tester, ReaderPop.scores);
    await settleReader(tester);
    expect(tester.state(scores), same(state));

    // On a tablet a long list doesn't end behind the keys either, and what
    // isn't a list stays above them.
    tester.view.physicalSize = const Size(1024, 768);
    await settleReader(tester);
    final keys = tester.getRect(find.byType(PianoDock)).top;
    expect(tester.getRect(scores).bottom, greaterThan(keys));
    expect(
      tester
          .hitTestOnBinding(Offset(100, keys + 40))
          .path
          .any((e) => e.target == tester.renderObject(scores)),
      isTrue,
    );
    open(tester, ReaderPop.practice);
    await settleReader(tester);
    expect(
      tester.getRect(find.byType(PracticePopover)).bottom,
      lessThanOrEqualTo(keys),
    );
    await closeReader(tester);
  });
}
