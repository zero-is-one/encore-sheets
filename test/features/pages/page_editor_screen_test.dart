import 'dart:async';

import 'package:encore_sheets/core/sample_data/sample_library.dart';
import 'package:encore_sheets/core/unsaved_work.dart';
import 'package:encore_sheets/core/widgets/app_toast.dart';
import 'package:encore_sheets/core/widgets/encore_widgets.dart';
import 'package:encore_sheets/features/import/paper/widgets/paper_dialog.dart';
import 'package:encore_sheets/features/links/deep_links.dart';
import 'package:encore_sheets/features/pages/page_editor_actions.dart';
import 'package:encore_sheets/features/pages/page_editor_screen.dart';
import 'package:encore_sheets/features/pages/widgets/page_editor_header.dart';
import 'package:encore_sheets/features/reader/settings/pages/passcode_pad.dart';
import 'package:encore_sheets/features/reader/settings/restrictions.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/localized_app.dart';

Future<void> _pump(
  WidgetTester tester, {
  Size size = const Size(1200, 900),
  int pages = 4,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    LocalizedApp(
      home: PageEditorScreen(
        score: sampleScores.first,
        pageCount: pages,
        thumbBuilder: (context, page) =>
            Center(child: Text('pdf $page', key: ValueKey('pdf-$page'))),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Finder _page(int page) => find.byKey(ValueKey('pdf-$page'));

/// Holds [page] until it lifts.
Future<TestGesture> _lift(WidgetTester tester, int page) async {
  final g = await tester.startGesture(tester.getCenter(_page(page)));
  await tester.pump(const Duration(milliseconds: 400));
  return g;
}

/// The pages laid out now, in reading order.
List<int> _order(WidgetTester tester, int pages) {
  final at = {
    for (var p = 1; p <= pages; p++)
      if (_page(p).evaluate().isNotEmpty) p: tester.getCenter(_page(p)),
  };
  return at.keys.toList()..sort((a, b) {
    final (x, y) = (at[a]!, at[b]!);
    return (y.dy - x.dy).abs() > 50
        ? x.dy.compareTo(y.dy)
        : x.dx.compareTo(y.dx);
  });
}

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);
  _escapeSavesTest();
  _linkSavesTest();

  testWidgets("opening hides Undo of the same score's pages only", (
    tester,
  ) async {
    late BuildContext context;
    await tester.pumpWidget(
      LocalizedApp(
        home: Builder(
          builder: (c) {
            context = c;
            return const SizedBox();
          },
        ),
      ),
    );
    final score = sampleScores.first;
    for (final (about, stays) in [
      (pagesToast(score.id), false),
      (pagesToast(score.id + 1), true),
      (null, true),
    ]) {
      showUndoToast(context, 'Changed', () {}, about: about);
      await tester.pump();
      expect(find.text('Undo'), findsOneWidget);
      unawaited(PageEditorScreen.open(context, score: score));
      await tester.pump();
      expect(find.text('Changed'), stays ? findsOneWidget : findsNothing);
      Navigator.of(context).popUntil((r) => r.isFirst);
      await tester.pump(const Duration(seconds: 1));
    }
    await tester.pump(const Duration(seconds: 8));
  });

  testWidgets('stays closed while something else changes the pages', (
    tester,
  ) async {
    final nav = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      LocalizedApp(navigatorKey: nav, home: const Text('home')),
    );
    final score = sampleScores.first;
    Widget editor(BuildContext _) => PageEditorScreen(
      score: score,
      pageCount: 4,
      thumbBuilder: (context, page) => Text('pdf $page'),
    );
    Future<void> refused() async {
      await tester.pumpAndSettle();
      expect(find.byType(PageEditorScreen), findsNothing);
      expect(find.textContaining('still being changed'), findsOneWidget);
      expect(pagesInHand, {score.id});
      await tester.pump(const Duration(seconds: 8));
    }

    pagesInHand.add(score.id);
    addTearDown(pagesInHand.clear);
    final home = tester.element(find.text('home'));
    unawaited(PageEditorScreen.open(home, score: score));
    await refused();
    // It began while the PDF was opening here.
    nav.currentState!.push(MaterialPageRoute<void>(builder: editor)).ignore();
    await refused();

    pagesInHand.clear();
    nav.currentState!.push(MaterialPageRoute<void>(builder: editor)).ignore();
    await tester.pumpAndSettle();
    expect(pagesInHand, {score.id});
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    // At once: Undo may come before it has slid away.
    expect(pagesInHand, isEmpty);
    await tester.pumpAndSettle();
  });

  testWidgets('closes without saving when the pages were replaced', (
    tester,
  ) async {
    final nav = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      LocalizedApp(navigatorKey: nav, home: const Text('home')),
    );
    final score = sampleScores.first;
    for (final button in ['Done', 'Extract to new score']) {
      nav.currentState!
          .push(
            MaterialPageRoute<void>(
              builder: (_) => Scaffold(
                body: PageEditorBody(
                  score: score,
                  pageCount: 4,
                  thumb: (context, page) =>
                      Text('pdf $page', key: ValueKey('pdf-$page')),
                ),
              ),
            ),
          )
          .ignore();
      await tester.pumpAndSettle();
      await tester.tap(_page(2));
      await tester.pumpAndSettle();
      if (button == 'Done') await tester.tap(find.text('Duplicate'));
      await tester.pumpAndSettle();
      Library.bumpRevision(score.id);
      await tester.tap(find.text(button));
      await tester.pumpAndSettle();
      expect(find.byType(PageEditorBody), findsNothing, reason: button);
      expect(find.textContaining('weren’t saved'), findsOneWidget);
      expect(pagesInHand, isEmpty);
      await tester.pump(const Duration(seconds: 8));
      await tester.pumpAndSettle();
    }
  });

  testWidgets('closes itself, not the dialog of a file that arrived while '
      'it saved', (tester) async {
    final nav = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      LocalizedApp(navigatorKey: nav, home: const Text('home')),
    );
    final score = sampleScores.first;
    nav.currentState!
        .push(
          MaterialPageRoute<void>(
            builder: (_) => Scaffold(
              body: PageEditorBody(
                score: score,
                pageCount: 4,
                thumb: (context, page) =>
                    Text('pdf $page', key: ValueKey('pdf-$page')),
              ),
            ),
          ),
        )
        .ignore();
    await tester.pumpAndSettle();
    await tester.tap(_page(2));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Duplicate'));
    await tester.pumpAndSettle();
    Library.bumpRevision(score.id);
    // Straight after Done, while it's still at work.
    tester.widget<PageEditorHeader>(find.byType(PageEditorHeader)).onDone();
    showDialog<void>(
      context: nav.currentContext!,
      builder: (_) => const Dialog(child: Text('settings')),
    ).ignore();
    await tester.pumpAndSettle();
    expect(find.text('settings'), findsOneWidget);
    expect(find.byType(PageEditorBody, skipOffstage: false), findsNothing);
    expect(pagesInHand, isEmpty);
    nav.currentState!.pop();
    await tester.pump(const Duration(seconds: 8));
    await tester.pumpAndSettle();
    expect(find.text('home'), findsOneWidget);
  });

  for (final (what, goes) in <(String, void Function())>[
    (
      'Rearrange locks',
      () => Restrictions.shared.update(
        () => Restrictions.shared.locked.add(Restriction.annotations),
      ),
    ),
    ('a link takes it away', () => UnsavedWork.save()!.ignore()),
  ]) {
    testWidgets('closes with its own dialogs, not that of a file, when $what', (
      tester,
    ) async {
      final r = Restrictions.shared
        ..passcode = '1234'
        ..locked.add(Restriction.importShare);
      addTearDown(
        () => r
          ..passcode = null
          ..locked.clear(),
      );
      tester.view.physicalSize = const Size(1200, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final nav = GlobalKey<NavigatorState>();
      await tester.pumpWidget(
        LocalizedApp(navigatorKey: nav, home: const Text('home')),
      );
      nav.currentState!
          .push(
            MaterialPageRoute<void>(
              builder: (_) => PageEditorScreen(
                score: sampleScores.first,
                pageCount: 4,
                thumbBuilder: (context, page) =>
                    Text('pdf $page', key: ValueKey('pdf-$page')),
              ),
            ),
          )
          .ignore();
      await tester.pumpAndSettle();
      await tester.tap(_page(2));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Duplicate'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Insert pages').first);
      await tester.pump();
      await tester.tap(find.text('Blank pages…'));
      await tester.pumpAndSettle();
      final add = find.text('Add your PDF');
      await tester.ensureVisible(add);
      await tester.pumpAndSettle();
      await tester.tap(add);
      await tester.pumpAndSettle();
      expect(find.byType(PasscodeCheck), findsOneWidget);
      showDialog<void>(
        context: nav.currentContext!,
        builder: (_) => const Dialog(child: Text('settings')),
      ).ignore();
      await tester.pumpAndSettle();

      goes();
      // As the app coming back does.
      tester.binding.scheduleFrame();
      await tester.pumpAndSettle();
      expect(find.text('settings'), findsOneWidget);
      for (final own in [PageEditorBody, PaperDialog, PasscodeCheck]) {
        expect(find.byType(own, skipOffstage: false), findsNothing);
      }
      expect(pagesInHand, isEmpty);
      nav.currentState!.pop();
      await tester.pump(const Duration(seconds: 8));
      await tester.pumpAndSettle();
      expect(find.text('home'), findsOneWidget);
    });
  }

  testWidgets('pages inserted before their score was replaced are not saved '
      'once Undo brings them back', (tester) async {
    tester.view.physicalSize = const Size(1200, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final nav = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      LocalizedApp(navigatorKey: nav, home: const Text('home')),
    );
    nav.currentState!
        .push(
          MaterialPageRoute<void>(
            builder: (_) => Scaffold(
              body: PageEditorBody(
                score: sampleScores.first,
                pageCount: 1,
                thumb: (context, page) => Text('pdf $page'),
              ),
            ),
          ),
        )
        .ignore();
    await tester.pumpAndSettle();
    final other = sampleScores.firstWhere((s) => s.title == 'Für Elise');
    Future<void> insert() async {
      await tester.tap(find.text('Insert pages').first);
      await tester.pump();
      await tester.tap(find.text('From another score…'));
      await tester.pump();
      await tester.tap(find.text('Für Elise'));
      await tester.pumpAndSettle();
    }

    final inserted = find.textContaining('Für Elise p.');
    await insert();
    for (var i = 0; i < other.pages; i++) {
      await tester.tap(inserted.at(i));
      await tester.pump();
    }
    // Past the toast over the bar.
    await tester.pump(const Duration(seconds: 8));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    expect(inserted, findsNothing);
    Library.bumpRevision(other.id);
    await insert();
    for (var i = 0; i < 2; i++) {
      await tester.sendKeyDownEvent(LogicalKeyboardKey.control);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyZ);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.control);
      await tester.pumpAndSettle();
    }
    expect(inserted, findsNWidgets(other.pages));
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    expect(find.textContaining('weren’t saved'), findsOneWidget);
    await tester.pump(const Duration(seconds: 8));
    await tester.pumpAndSettle();
  });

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

  testWidgets('dragging a selected page moves the whole selection', (
    tester,
  ) async {
    await _pump(tester, pages: 5);
    for (final p in [2, 4, 5]) {
      await tester.tap(_page(p));
    }
    await tester.pumpAndSettle();
    final target = tester.getRect(_page(1)).centerLeft + const Offset(4, 0);
    final g = await _lift(tester, 4);
    expect(find.text('3 pages'), findsOneWidget);
    await g.moveTo(target);
    await tester.pump();
    await g.up();
    await tester.pumpAndSettle();
    expect(find.text('3 pages'), findsNothing);
    expect(_order(tester, 5), [2, 4, 5, 1, 3]);
    expect(find.text('3 selected'), findsOneWidget);

    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(_order(tester, 5), [1, 2, 3, 4, 5]);
  });

  testWidgets('every page being dragged looks lifted', (tester) async {
    await _pump(tester, pages: 5);
    for (final p in [1, 2, 3, 4, 5]) {
      if (p != 3) await tester.tap(_page(p));
    }
    await tester.pumpAndSettle();
    final g = await _lift(tester, 1);
    double dim(int p) => tester
        .widget<Opacity>(
          find
              .descendant(
                of: find.byKey(ValueKey(p)),
                matching: find.byType(Opacity),
              )
              .first,
        )
        .opacity;
    expect([for (var p = 1; p <= 5; p++) dim(p)], [0.3, 0.3, 1, 0.3, 0.3]);
    // Let go outside the grid: nothing moves.
    await g.moveTo(const Offset(600, 20));
    await tester.pump();
    await g.up();
    await tester.pumpAndSettle();
    expect([for (var p = 1; p <= 5; p++) dim(p)], everyElement(1));
    expect(_order(tester, 5), [1, 2, 3, 4, 5]);
  });

  testWidgets('an unselected page moves alone', (tester) async {
    await _pump(tester);
    await tester.tap(_page(1));
    await tester.tap(_page(2));
    await tester.pumpAndSettle();
    final target = tester.getRect(_page(1)).centerLeft + const Offset(4, 0);
    final g = await _lift(tester, 4);
    expect(find.textContaining(RegExp(r'^\d+ pages$')), findsNothing);
    await g.moveTo(target);
    await tester.pump();
    await g.up();
    await tester.pumpAndSettle();
    expect(_order(tester, 4), [4, 1, 2, 3]);
  });

  testWidgets('a drag held at the edge scrolls, then drops under the finger', (
    tester,
  ) async {
    const pages = 60;
    await _pump(tester, size: const Size(800, 900), pages: pages);
    await tester.tap(_page(1));
    await tester.tap(_page(2));
    await tester.pumpAndSettle();
    final position = tester
        .state<ScrollableState>(
          find.descendant(
            of: find.byType(GridView),
            matching: find.byType(Scrollable),
          ),
        )
        .position;

    final g = await _lift(tester, 1);
    // Over where the action bar was; the finger then holds still.
    await g.moveTo(const Offset(400, 890));
    for (var i = 0; i < 600; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(position.pixels, position.maxScrollExtent);
    expect(find.text('Move to end'), findsOneWidget);
    await g.up();
    await tester.pumpAndSettle();
    expect(_order(tester, pages).reversed.take(3), [2, 1, 60]);

    // And back up, over the header too.
    final up = await _lift(tester, 60);
    await up.moveTo(const Offset(40, 30));
    for (var i = 0; i < 600; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(position.pixels, 0);
    await up.moveTo(const Offset(30, 200));
    await tester.pump();
    await up.up();
    await tester.pumpAndSettle();
    expect(_order(tester, pages).take(2), [60, 3]);
  });

  testWidgets('Undo is gray until there is a change; Ctrl+Z and Cmd+Z undo', (
    tester,
  ) async {
    await _pump(tester);
    bool enabled() =>
        tester
            .widget<SoftButton>(find.widgetWithText(SoftButton, 'Undo'))
            .onTap !=
        null;
    expect(enabled(), isFalse);
    for (final key in [
      LogicalKeyboardKey.controlLeft,
      LogicalKeyboardKey.metaLeft,
    ]) {
      await tester.tap(_page(2));
      await tester.pump();
      await tester.tap(find.text('Delete'));
      await tester.pumpAndSettle();
      expect(_page(2), findsNothing);
      expect(enabled(), isTrue);
      await tester.sendKeyDownEvent(key);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyZ);
      await tester.sendKeyUpEvent(key);
      await tester.pumpAndSettle();
      expect(_order(tester, 4), [1, 2, 3, 4]);
      expect(enabled(), isFalse);
      await tester.tap(_page(2));
      await tester.pump();
    }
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

void _linkSavesTest() {
  testWidgets('a link saves the changes before it takes the editor away', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    Library.shared = Library.sample();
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
    // Nothing to wait for yet.
    expect(UnsavedWork.save(), isNull);
    await tester.tap(find.byKey(const ValueKey('pdf-2')));
    await tester.pump();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();

    DeepLinks(
      nav,
      links: const Stream.empty(),
    ).open(Uri.parse('encore://score/9999'));
    await tester.pumpAndSettle();
    // Saved, so it closed; then the link had its say.
    expect(find.byType(PageEditorScreen), findsNothing);
    expect(find.text('That score isn\'t in this library'), findsOneWidget);
    await tester.pump(const Duration(seconds: 8));
    await tester.pumpAndSettle();
    expect(UnsavedWork.save(), isNull);
  });
}
