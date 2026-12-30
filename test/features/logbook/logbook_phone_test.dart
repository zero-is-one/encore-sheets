import 'package:encore_sheets/features/logbook/goals/goal_card.dart';
import 'package:encore_sheets/features/logbook/goals/goal_ring.dart';
import 'package:encore_sheets/features/logbook/logbook_models.dart';
import 'package:encore_sheets/features/logbook/logbook_screen.dart';
import 'package:encore_sheets/l10n/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/localized_app.dart';
import '../../helpers/phone_sizes.dart';

/// Ninety days of an hour and a half, so there's a streak too.
final _logs = [
  for (var d = 0; d < 90; d++)
    DayLog(
      date: DateTime(2025, 9, 1 + d),
      items: const [
        PlayEntry(id: 's1', title: 'Waltz', minutes: 83, views: 12),
      ],
      setlists: const [],
    ),
];

Future<void> _pump(WidgetTester tester, {Locale locale = const Locale('en')}) =>
    tester
        .pumpWidget(
          LocalizedApp(
            locale: locale,
            home: LogbookScreen(logs: _logs),
          ),
        )
        .then((_) => tester.pumpAndSettle());

Finder get _page => find.byType(CustomScrollView);

void main() {
  for (final c in phoneCases) {
    testWidgets('every tab scrolls whole on $c', (tester) async {
      setScreen(tester, c.size, scale: c.scale);
      await _pump(tester, locale: c.locale);
      final tabs = tester.widgetList<Text>(
        find.descendant(
          of: find.byType(PinnedHeaderSliver),
          matching: find.byType(Text),
        ),
      );
      final close = lookupAppLocalizations(c.locale).commonClose;
      final names = [for (final t in tabs) t.data!];
      expect(names, hasLength(3));
      for (final name in names) {
        final tab = find.descendant(
          of: find.byType(PinnedHeaderSliver),
          matching: find.text(name),
        );
        await tester.tap(tab);
        await tester.pumpAndSettle();
        for (var i = 0; i < 6; i++) {
          await tester.drag(_page, const Offset(0, -200));
          await tester.pumpAndSettle();
        }
        expect(tester.takeException(), isNull);
        // Stuck to the top, or everything is in view.
        final position = tester
            .state<ScrollableState>(find.byType(Scrollable).first)
            .position;
        expect(
          tester.getRect(tab).top < 40 ||
              position.pixels == position.maxScrollExtent,
          isTrue,
        );
        expect(find.byTooltip(close).hitTestable(), findsOneWidget);
      }
    });
  }

  testWidgets('the tabs stick with Close, and a new tab starts at its top', (
    tester,
  ) async {
    setScreen(tester, const Size(640, 320));
    await _pump(tester);
    expect(find.byTooltip('Close'), findsOneWidget);
    final title = find.text('Logbook');
    expect(title, findsOneWidget);
    for (var i = 0; i < 3; i++) {
      await tester.drag(_page, const Offset(0, -200));
      await tester.pumpAndSettle();
    }
    expect(title.hitTestable(), findsNothing);
    expect(find.byTooltip('Close').hitTestable(), findsOneWidget);
    await tester.tap(find.text('Goals'));
    await tester.pumpAndSettle();
    final bar = tester.getRect(find.text('Goals'));
    expect(bar.top, lessThan(40));
    expect(
      tester.getRect(find.byType(GoalCard).first).top,
      greaterThan(bar.bottom),
    );
    expect(find.byTooltip('Close').hitTestable(), findsOneWidget);
  });

  testWidgets('the total has its own row and the rest go in pairs', (
    tester,
  ) async {
    setScreen(tester, const Size(360, 740));
    await _pump(tester);
    double top(String label) => tester.getTopLeft(find.text(label)).dy;
    expect(top('Total time'), lessThan(top('Days played')));
    expect(top('Days played'), top('Average per day'));
    expect(top('Average per day'), lessThan(top('Days in a row')));
  });

  testWidgets('a goal opens at its top and shares over the whole screen', (
    tester,
  ) async {
    setScreen(tester, const Size(640, 320));
    await _pump(tester);
    await tester.tap(find.text('Goals'));
    await tester.pumpAndSettle();
    for (var i = 0; i < 2; i++) {
      await tester.drag(_page, const Offset(0, -150));
      await tester.pumpAndSettle();
    }
    await tester.tap(find.byType(GoalCard).hitTestable().first);
    await tester.pumpAndSettle();
    expect(find.text('Goals').hitTestable(), findsWidgets);
    final result = find.byType(GoalRing).hitTestable().first;
    await tester.ensureVisible(result);
    await tester.pumpAndSettle();
    await tester.tap(find.byType(GoalRing).hitTestable().first);
    await tester.pumpAndSettle();
    expect(find.text('Share'), findsOneWidget);
    await tester.ensureVisible(find.text('Cancel'));
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(find.text('Share'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  for (final (size, below) in const [
    (Size(320, 640), false), // one wide card to a row
    (Size(360, 740), true),
    (Size(800, 1280), true), // three narrow cards beside the sidebar
    (Size(1280, 800), false),
    (Size(740, 1100), false),
  ]) {
    testWidgets('the small ring is clear of the large one at $size', (
      tester,
    ) async {
      setScreen(tester, size);
      await _pump(tester);
      await tester.tap(find.text('Goals'));
      await tester.pumpAndSettle();
      var checked = 0;
      for (final card in find.byType(GoalCard).evaluate()) {
        final rings = find.descendant(
          of: find.byWidget(card.widget),
          matching: find.byType(GoalRing),
        );
        if (rings.evaluate().length < 2) continue;
        final (big, small) = (
          tester.getRect(rings.first),
          tester.getRect(rings.last),
        );
        expect(
          (big.center - small.center).distance,
          greaterThan((big.width + small.width) / 2),
        );
        expect(small.top >= big.bottom, below);
        checked++;
      }
      expect(checked, greaterThan(0));
      expect(tester.takeException(), isNull);
    });
  }
}
