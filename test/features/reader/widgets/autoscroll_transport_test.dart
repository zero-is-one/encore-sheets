import 'package:encore_sheets/core/widgets/encore_widgets.dart';
import 'package:encore_sheets/features/reader/reader_models.dart';
import 'package:encore_sheets/features/reader/widgets/autoscroll_transport.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../../../helpers/localized_app.dart';

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  Future<List<String>> pump(
    WidgetTester tester, {
    bool setlist = false,
    bool paged = false,
    bool running = false,
  }) async {
    final calls = <String>[];
    final countdown = ValueNotifier<TurnCountdown>((progress: 0.5, left: 6));
    addTearDown(countdown.dispose);
    await tester.pumpWidget(
      LocalizedApp(
        home: Scaffold(
          body: Center(
            child: AutoscrollTransport(
              paged: paged,
              running: running,
              seconds: paged ? 12 : 18,
              countdown: countdown,
              next: true,
              onPlay: () => calls.add('play'),
              onSlower: () => calls.add('slower'),
              onFaster: () => calls.add('faster'),
              onAddTime: () => calls.add('add'),
              onLock: () => calls.add('lock'),
              onNext: setlist ? () => calls.add('next') : null,
            ),
          ),
        ),
      ),
    );
    return calls;
  }

  testWidgets('scrolling transport plays, changes speed, and locks', (
    tester,
  ) async {
    final calls = await pump(tester, setlist: true);
    expect(find.text('18 s a screen'), findsOneWidget);
    expect(find.textContaining('Next page in'), findsNothing);
    await tester.tap(find.byTooltip('Start scrolling'));
    await tester.tap(find.text('Slower'));
    await tester.tap(find.text('Faster'));
    await tester.tap(find.text('Continue into next piece'));
    await tester.tap(find.text('Lock the page'));
    expect(calls, ['play', 'slower', 'faster', 'next', 'lock']);
    expect(find.byTooltip('Close'), findsNothing);
  });

  testWidgets('next-piece row only shows in a setlist', (tester) async {
    await pump(tester);
    expect(find.text('Continue into next piece'), findsNothing);
    expect(find.text('Lock the page'), findsOneWidget);
  });

  testWidgets('paged transport times pages and adds time while running', (
    tester,
  ) async {
    final calls = await pump(tester, paged: true, running: true);
    expect(find.text('12 s a page'), findsOneWidget);
    expect(find.text('Next page in 6 s'), findsOneWidget);
    expect(find.bySemanticsLabel('6 seconds to the next page'), findsOneWidget);
    await tester.tap(find.byTooltip('+5 s this page'));
    expect(calls, ['add']);
  });

  testWidgets('Each move shows only when given, and picks a step', (
    tester,
  ) async {
    await pump(tester);
    expect(find.text('EACH MOVE'), findsNothing);

    ScrollMove? picked;
    final countdown = ValueNotifier<TurnCountdown>((progress: 0, left: 0));
    addTearDown(countdown.dispose);
    await tester.pumpWidget(
      LocalizedApp(
        home: Scaffold(
          body: Center(
            child: AutoscrollTransport(
              paged: false,
              running: false,
              seconds: 18,
              countdown: countdown,
              next: true,
              onPlay: () {},
              onSlower: () {},
              onFaster: () {},
              onAddTime: () {},
              onLock: () {},
              move: ScrollMove.smooth,
              onMove: (m) => picked = m,
            ),
          ),
        ),
      ),
    );
    expect(find.text('EACH MOVE'), findsOneWidget);
    expect(find.text('Smooth'), findsOneWidget);
    await tester.tap(find.text('½'));
    expect(picked, ScrollMove.half);
  });

  testWidgets('Slower and Faster share a row of their own, half each', (
    tester,
  ) async {
    await pump(tester, paged: true, running: true);
    Rect button(String label) => tester.getRect(
      find.ancestor(of: find.text(label), matching: find.byType(Tap)).first,
    );
    final slower = button('Slower');
    final faster = button('Faster');
    expect(slower.width, faster.width);
    // Room for the longest label ("Langsommere") with its icon and padding.
    expect(slower.width, greaterThanOrEqualTo(135));
    expect(slower.top, faster.top);
    expect(slower.top, greaterThan(tester.getRect(find.text('+5 s')).bottom));
  });

  testWidgets('paged transport hides +5 s until it runs', (tester) async {
    await pump(tester, paged: true);
    expect(find.byTooltip('Start turning pages'), findsOneWidget);
    expect(find.byTooltip('+5 s this page'), findsNothing);
  });
}
