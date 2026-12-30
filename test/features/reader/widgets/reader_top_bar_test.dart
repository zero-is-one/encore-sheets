import 'package:encore_sheets/core/sample_data/sample_library.dart';
import 'package:encore_sheets/core/theme/encore_colors.dart';
import 'package:encore_sheets/core/widgets/press_tap.dart';
import 'package:encore_sheets/core/widgets/top_bar_icons.dart';
import 'package:encore_sheets/features/reader/practice/metronome.dart';
import 'package:encore_sheets/features/reader/reader_models.dart';
import 'package:encore_sheets/features/reader/widgets/reader_title_block.dart';
import 'package:encore_sheets/features/reader/widgets/reader_top_bar.dart';
import 'package:encore_sheets/features/reader/widgets/top_bar_button.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../../../helpers/localized_app.dart';

Future<List<ReaderPop>> _pump(
  WidgetTester tester,
  double width, {
  Metronome? metronome,
  Setlist? setlist,
  int setlistSlot = -1,
  Score? score,
  ReaderPop? openPop,
  double height = 1000,
  double textScale = 1,
}) async {
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  tester.view.physicalSize = Size(width, height);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final opened = <ReaderPop>[];
  await tester.pumpWidget(
    LocalizedApp(
      home: Scaffold(
        body: Align(
          alignment: Alignment.topCenter,
          child: ReaderTopBar(
            score: score ?? sampleScores.first,
            setlist: setlist,
            setlistSlot: setlistSlot,
            openPop: openPop,
            onPop: opened.add,
            onAnnotate: () {},
            metronome: metronome ?? Metronome(),
          ),
        ),
      ),
    ),
  );
  return opened;
}

void main() {
  setUp(() => GoogleFonts.config.allowRuntimeFetching = false);

  testWidgets('turns reuse buttons but target the new score', (tester) async {
    final first = await _pump(tester, 640, score: sampleScores.first);
    final scores = find.byWidgetPredicate(
      (w) => w is Tooltip && w.message == 'Scores',
    );
    final original = tester.widget<Tooltip>(scores);
    final next = await _pump(tester, 640, score: sampleScores.last);
    expect(tester.widget<Tooltip>(scores), same(original));
    await tester.tap(scores);
    expect(first, isEmpty);
    expect(next, [ReaderPop.scores]);

    await _pump(tester, 640, openPop: ReaderPop.scores);
    expect(tester.widget<Tooltip>(scores), isNot(same(original)));
  });

  const wide = 1300.0;

  testWidgets('shows only the page count without a composer', (tester) async {
    await _pump(
      tester,
      wide,
      score: sampleScores.first.copyWith(composer: '', pages: 1),
    );
    expect(find.text('1 page'), findsOneWidget);
    expect(find.textContaining('·'), findsNothing);
  });

  const names = [
    'Scores',
    'Setlists',
    'Search',
    'Import',
    'Annotate',
    'Bookmarks',
    'Practice tools',
    'More',
  ];

  for (final width in [640.0, 800.0, wide]) {
    testWidgets('shows icons with tooltips at $width', (tester) async {
      final opened = await _pump(tester, width);

      for (final name in names) {
        await tester.tap(find.byTooltip(name));
        expect(find.text(name), findsNothing);
      }
      expect(opened, [
        ReaderPop.scores,
        ReaderPop.setlists,
        ReaderPop.search,
        ReaderPop.import,
        ReaderPop.bookmarks,
        ReaderPop.practice,
        ReaderPop.tools,
      ]);
    });
  }

  testWidgets('a phone has the title above all eight buttons', (tester) async {
    Library.shared = Library.sample();
    final setlist = sampleSetlists.first;
    for (final (width, scale) in [
      (320.0, 1.0),
      (360.0, 1.0),
      (390.0, 1.6),
      (430.0, 1.0),
      (527.0, 1.0),
    ]) {
      for (final list in [null, setlist]) {
        final opened = await _pump(
          tester,
          width,
          setlist: list,
          setlistSlot: list == null ? -1 : 1,
          textScale: scale,
        );
        expect(tester.takeException(), isNull);
        final title = tester.getRect(find.byType(ReaderTitleBlock));
        final buttons = [
          for (final name in names) tester.getRect(find.byTooltip(name)),
        ];
        for (final b in buttons) {
          expect(b.top, greaterThanOrEqualTo(title.bottom));
          expect(b.width, greaterThanOrEqualTo(width < 360 ? 38 : 43));
          expect(b.size, buttons.first.size);
        }
        for (var i = 1; i < buttons.length; i++) {
          expect(
            buttons[i].left,
            greaterThanOrEqualTo(buttons[i - 1].right - 0.01),
          );
        }
        expect(title.center.dx, moreOrLessEquals(width / 2, epsilon: 0.5));
        // The bar's bottom edge has a border.
        expect(
          ReaderTopBar.heightIn(tester.element(find.byType(ReaderTopBar))),
          buttons.first.bottom,
        );
        expect(find.byKey(ReaderTitleBlock.lineKey), findsNothing);
        await tester.tapAt(title.center);
        await tester.tap(find.byTooltip('Search'));
        await tester.tap(find.byTooltip('Import'));
        expect(opened, [ReaderPop.info, ReaderPop.search, ReaderPop.import]);
      }
    }
  });

  testWidgets('keeps Search and Import where four icons fit', (tester) async {
    await _pump(tester, 640);

    expect(find.byTooltip('Search'), findsOneWidget);
    expect(find.byTooltip('Import'), findsOneWidget);
  });

  testWidgets('buttons are alike in portrait and landscape', (tester) async {
    for (final (portrait, landscape) in [
      (744.0, 1133.0),
      (800.0, 1280.0),
      (1024.0, 1366.0),
    ]) {
      final sizes = <Size>{};
      for (final (w, h) in [(portrait, landscape), (landscape, portrait)]) {
        await _pump(tester, w, height: h);
        sizes.addAll([
          for (final n in names) tester.getSize(find.byTooltip(n)),
        ]);
        for (final icon in tester.widgetList<Icon>(
          find.descendant(
            of: find.byType(TopBarButton),
            matching: find.byType(Icon),
          ),
        )) {
          expect(icon.size, moreOrLessEquals(24));
        }
        // The title is in the middle of the bar.
        expect(
          tester.getCenter(find.byType(ReaderTitleBlock)).dx,
          moreOrLessEquals(w / 2, epsilon: 0.5),
        );
      }
      expect(sizes, {const Size(48, 56)});
    }
  });

  testWidgets('a long title keeps clear of the buttons', (tester) async {
    final score = sampleScores.first.copyWith(title: 'A long title ' * 10);
    for (final (width, gap) in [(530.0, 8.0), (744.0, 16.0)]) {
      await _pump(tester, width, score: score);
      final title = tester.getRect(find.byType(ReaderTitleBlock));
      expect(
        title.left - tester.getRect(find.byTooltip('Import')).right,
        moreOrLessEquals(gap),
      );
      expect(
        tester.getRect(find.byTooltip('Annotate')).left - title.right,
        moreOrLessEquals(gap),
      );
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('only an open menu draws the line', (tester) async {
    final metronome = Metronome();
    addTearDown(metronome.dispose);
    await _pump(tester, 820, metronome: metronome);
    metronome.toggle();
    await tester.pump();
    expect(find.byKey(TopBarButton.lineKey), findsNothing);
    metronome.toggle();

    await _pump(tester, 820, openPop: ReaderPop.bookmarks);
    final line = find.byKey(TopBarButton.lineKey);
    expect(
      find.descendant(of: find.byTooltip('Bookmarks'), matching: line),
      findsOneWidget,
    );
    expect(line, findsOneWidget);
  });

  testWidgets('buttons take presses over their whole height', (tester) async {
    final opened = await _pump(tester, 820, openPop: ReaderPop.scores);
    final box = tester.getRect(find.byTooltip('Scores'));

    await tester.tapAt(box.topCenter + const Offset(0, 1));
    await tester.tapAt(box.bottomCenter - const Offset(0, 1));
    expect(opened, [ReaderPop.scores, ReaderPop.scores]);
  });

  testWidgets('buttons are the same size on a phone', (tester) async {
    for (final (w, h) in [(530.0, 1000.0), (900.0, 400.0)]) {
      await _pump(tester, w, height: h);
      final sizes = {
        for (final name in names) tester.getSize(find.byTooltip(name)),
      };
      expect(sizes, {Size(w < 562 ? 44 : 48, 56)});
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('a running metronome shows its tempo without moving buttons', (
    tester,
  ) async {
    final metronome = Metronome();
    addTearDown(metronome.dispose);
    final opened = await _pump(tester, 640, metronome: metronome);
    Rect at(String tooltip) => tester.getRect(find.byTooltip(tooltip));
    final before = [at('Annotate'), at('Bookmarks'), at('More')];

    metronome.toggle();
    await tester.pump();

    expect(find.text('120'), findsOneWidget);
    expect(find.byTooltip('Practice tools · 120 BPM'), findsOneWidget);
    expect([at('Annotate'), at('Bookmarks'), at('More')], before);
    await tester.tap(find.text('120'));
    expect(opened, [ReaderPop.practice]);

    metronome.toggle();
    await tester.pump();
    expect(find.text('120'), findsNothing);
  });

  testWidgets('the setlist eyebrow and title are one tap target', (
    tester,
  ) async {
    Library.shared = Library.sample();
    final setlist = sampleSetlists.first;
    final score = Library.shared.tryById(setlist.scoreIds[1])!;
    final opened = await _pump(
      tester,
      1200,
      setlist: setlist,
      setlistSlot: 1,
      score: score,
    );
    final block = find.byType(ReaderTitleBlock);

    expect(
      find.descendant(of: block, matching: find.byType(PressTap)),
      findsOneWidget,
    );
    await tester.tap(find.textContaining('2 of 5'));
    await tester.tap(find.text(score.title));
    expect(opened, [ReaderPop.info, ReaderPop.info]);
  });

  testWidgets('the setlist line is as wide as the setlist name, on the '
      'bar\'s bottom edge like the amber line', (tester) async {
    Library.shared = Library.sample();
    final setlist = sampleSetlists.first;
    final score = Library.shared.tryById(setlist.scoreIds[1])!;
    await _pump(
      tester,
      1200,
      setlist: setlist,
      setlistSlot: 1,
      score: score,
      openPop: ReaderPop.scores,
    );

    final line = tester.getRect(find.byKey(ReaderTitleBlock.lineKey));
    final name = tester.getRect(find.textContaining('2 of 5'));
    final amber = tester.getRect(find.byKey(TopBarButton.lineKey));
    expect(line.width, moreOrLessEquals(name.width, epsilon: 0.5));
    expect(line.center.dx, moreOrLessEquals(name.center.dx, epsilon: 0.5));
    expect(line.height, amber.height);
    expect(line.bottom, amber.bottom);
  });

  testWidgets('a gray caret follows the title, up while its menu is open', (
    tester,
  ) async {
    await _pump(tester, 640);
    final caret = find.descendant(
      of: find.byKey(ReaderTitleBlock.caretKey),
      matching: find.byType(Icon),
    );
    expect(tester.widget<Icon>(caret).icon, TablerIcons.chevron_down);
    expect(tester.widget<Icon>(caret).color, EncoreColors.textMuted);
    expect(
      tester.getRect(caret).left,
      greaterThanOrEqualTo(
        tester.getRect(find.text(sampleScores.first.title)).right,
      ),
    );
    expect(find.byKey(ReaderTitleBlock.lineKey), findsNothing);

    await _pump(tester, 640, openPop: ReaderPop.info);
    expect(tester.widget<Icon>(caret).icon, TablerIcons.chevron_up);
  });

  testWidgets('the title alone is one tap target outside a setlist', (
    tester,
  ) async {
    final opened = await _pump(tester, 640);
    final block = find.byType(ReaderTitleBlock);

    expect(
      find.descendant(of: block, matching: find.byType(PressTap)),
      findsOneWidget,
    );
    await tester.tap(find.text(sampleScores.first.title));
    expect(opened, [ReaderPop.info]);
  });

  testWidgets('the open popover\'s button turns amber', (tester) async {
    await _pump(tester, 640, openPop: ReaderPop.bookmarks);

    final icon = tester.widget<Icon>(
      find.descendant(
        of: find.byTooltip('Bookmarks'),
        matching: find.byType(Icon),
      ),
    );
    expect(icon.color, EncoreColors.amber);
  });

  testWidgets('Import looks like the other library buttons', (tester) async {
    final opened = await _pump(tester, wide);

    await tester.tap(find.byTooltip('Import'));
    expect(opened, [ReaderPop.import]);
    expect(find.byIcon(TopBarIcons.import), findsOneWidget);
    expect(find.byIcon(TablerIcons.plus), findsNothing);
  });

  testWidgets('sliding across the library buttons opens each menu', (
    tester,
  ) async {
    final opened = await _pump(tester, wide);

    final drag = await tester.startGesture(
      tester.getCenter(find.byTooltip('Scores')),
    );
    for (final name in ['Scores', 'Setlists', 'Search', 'Import']) {
      // Twice over each button: it only opens once.
      final at = tester.getCenter(find.byTooltip(name));
      await drag.moveTo(at + const Offset(20, 0));
      await drag.moveTo(at + const Offset(21, 0));
    }
    await drag.up();
    await tester.pump();

    expect(opened, [
      ReaderPop.scores,
      ReaderPop.setlists,
      ReaderPop.search,
      ReaderPop.import,
    ]);
  });

  testWidgets('a button acts on press, before the finger lifts', (
    tester,
  ) async {
    final opened = await _pump(tester, wide);

    final press = await tester.startGesture(
      tester.getCenter(find.byTooltip('Setlists')),
    );
    expect(opened, [ReaderPop.setlists]);
    await press.up();
    expect(opened, [ReaderPop.setlists]);
  });

  testWidgets('pressing the open menu shuts it, sliding on opens the next', (
    tester,
  ) async {
    final opened = await _pump(tester, wide, openPop: ReaderPop.scores);

    final drag = await tester.startGesture(
      tester.getCenter(find.byTooltip('Scores')),
    );
    await drag.moveBy(const Offset(30, 0));
    await drag.moveTo(tester.getCenter(find.byTooltip('Setlists')));
    await drag.up();
    await tester.pump();

    expect(opened, [ReaderPop.scores, ReaderPop.setlists]);
  });
}
