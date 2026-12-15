import 'dart:async';

import 'package:encore_sheets/core/sample_data/sample_library.dart';
import 'package:encore_sheets/features/pages/page_editor_screen.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/localized_app.dart';

Future<void> _pump(
  WidgetTester tester, {
  Size size = const Size(1200, 900),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    LocalizedApp(
      home: PageEditorScreen(
        score: sampleScores.first,
        pageCount: 4,
        thumbBuilder: (context, page) =>
            Center(child: Text('pdf $page', key: ValueKey('pdf-$page'))),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);
  _escapeSavesTest();

  testWidgets('shows every page with its position', (tester) async {
    await _pump(tester);
    expect(find.text('Rearrange pages'), findsOneWidget);
    for (var p = 1; p <= 4; p++) {
      expect(find.byKey(ValueKey('pdf-$p')), findsOneWidget);
    }
    expect(find.textContaining('selected'), findsNothing);
  });

  testWidgets('selecting shows the action bar; delete removes', (tester) async {
    await _pump(tester);
    await tester.tap(find.byKey(const ValueKey('pdf-2')));
    await tester.tap(find.byKey(const ValueKey('pdf-3')));
    await tester.pump();
    expect(find.text('2 selected'), findsOneWidget);

    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('pdf-2')), findsNothing);
    expect(find.byKey(const ValueKey('pdf-3')), findsNothing);
    expect(find.textContaining('selected'), findsNothing);
  });

  testWidgets('extract shows a toast and clears the selection', (tester) async {
    await _pump(tester);
    await tester.tap(find.byKey(const ValueKey('pdf-2')));
    await tester.tap(find.byKey(const ValueKey('pdf-3')));
    await tester.pump();
    await tester.tap(find.text('Extract to new score'));
    await tester.pump();
    expect(
      find.text("Extracted 2 pages to 'Minuet in G Major (pages 2–3)'"),
      findsOneWidget,
    );
    expect(find.text('2 selected'), findsNothing);
  });

  testWidgets('insert from another score adds labelled pages', (tester) async {
    await _pump(tester);
    await tester.tap(find.text('Insert pages').first);
    await tester.pump();
    await tester.tap(find.text('From another score…'));
    await tester.pump();
    await tester.tap(find.text('Für Elise'));
    await tester.pumpAndSettle();
    expect(find.text('Für Elise p.1'), findsOneWidget);
  });

  testWidgets('insert blank pages adds as many as asked', (tester) async {
    await _pump(tester);
    await tester.tap(find.byKey(const ValueKey('pdf-1')));
    await tester.tap(find.text('Insert pages').first);
    await tester.pump();
    await tester.tap(find.text('Blank pages…'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Grand staff'));
    await tester.pump();
    await tester.tap(find.text('Insert 2 pages'));
    await tester.pumpAndSettle();
    expect(find.text('Grand staff p.1'), findsOneWidget);
    expect(find.text('Grand staff p.2'), findsOneWidget);
    // After the selected page.
    expect(
      tester.getCenter(find.text('Grand staff p.1')).dx,
      lessThan(tester.getCenter(find.byKey(const ValueKey('pdf-2'))).dx),
    );
  });

  testWidgets('long-press drag moves a page before another', (tester) async {
    await _pump(tester);
    final first = tester.getRect(find.byKey(const ValueKey('pdf-1')));
    final g = await tester.startGesture(
      tester.getCenter(find.byKey(const ValueKey('pdf-4'))),
    );
    await tester.pump(const Duration(milliseconds: 400));
    await g.moveTo(first.centerLeft + const Offset(4, 0));
    await tester.pump();
    await g.moveTo(first.centerLeft + const Offset(2, 0));
    await tester.pump();
    await g.up();
    await tester.pumpAndSettle();
    final x = [
      for (var p = 1; p <= 4; p++)
        tester.getCenter(find.byKey(ValueKey('pdf-$p'))).dx,
    ];
    expect(x[3] < x[0], isTrue, reason: 'page 4 now comes first');
  });

  testWidgets('short of room, Delete then the others become icons', (
    tester,
  ) async {
    await _pump(tester, size: const Size(1400, 900));
    await tester.tap(find.byKey(const ValueKey('pdf-2')));
    await tester.pump();

    const others = ['Rotate left', 'Rotate right', 'Duplicate'];
    final extract = find.text('Extract to new score');
    bool shown(String label) => find.text(label).evaluate().isNotEmpty;
    final stages = <int>[];
    for (var width = 1400.0; width >= 400; width -= 5) {
      tester.view.physicalSize = Size(width, 900);
      await tester.pump();
      final labels = others.where(shown).length;
      expect(labels, anyOf(0, others.length));
      final stage = shown('Delete') ? 0 : (labels > 0 ? 1 : 2);
      if (stages.isEmpty || stages.last != stage) stages.add(stage);
      expect(extract, findsOneWidget);
      // Never scrolls while there are still labels to drop.
      if (stage < 2) {
        final bar = find.ancestor(
          of: extract,
          matching: find.byType(Scrollable),
        );
        final position = tester.state<ScrollableState>(bar.first).position;
        expect(position.maxScrollExtent, 0, reason: 'at width $width');
      }
    }
    expect(stages, [0, 1, 2]);

    tester.view.physicalSize = const Size(700, 900);
    await tester.pump();
    await tester.tap(find.byTooltip('Delete'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('pdf-2')), findsNothing);
  });

  testWidgets('narrow portrait window still lays out', (tester) async {
    await _pump(tester, size: const Size(420, 900));
    expect(find.byKey(const ValueKey('pdf-1')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

void _escapeSavesTest() {
  testWidgets('Escape with changes saves, offers Undo and leaves', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final nav = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      LocalizedApp(navigatorKey: nav, home: const Text('home')),
    );
    unawaited(
      nav.currentState!.push(
        MaterialPageRoute<void>(
          builder: (_) => PageEditorScreen(
            score: sampleScores.first,
            pageCount: 4,
            thumbBuilder: (context, page) =>
                Center(child: Text('pdf $page', key: ValueKey('pdf-$page'))),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('pdf-2')));
    await tester.pump();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.text('home'), findsOneWidget);
    expect(find.text('Page changes saved'), findsOneWidget);
    expect(find.text('Undo'), findsOneWidget);
    await tester.pump(const Duration(seconds: 8));
  });
}
