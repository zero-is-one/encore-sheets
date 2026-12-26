import 'package:encore_sheets/core/l10n/l10n.dart';
import 'package:encore_sheets/core/sample_data/sample_library.dart';
import 'package:encore_sheets/core/theme/encore_colors.dart';
import 'package:encore_sheets/core/widgets/press_tap.dart';
import 'package:encore_sheets/features/reader/practice/metronome.dart';
import 'package:encore_sheets/features/reader/reader_models.dart';
import 'package:encore_sheets/features/reader/widgets/reader_title_block.dart';
import 'package:encore_sheets/features/reader/widgets/reader_top_bar.dart';
import 'package:encore_sheets/features/reader/widgets/toolbar_button.dart';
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
  Locale locale = const Locale('en'),
}) async {
  tester.view.physicalSize = Size(width, height);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final opened = <ReaderPop>[];
  await tester.pumpWidget(
    LocalizedApp(
      locale: locale,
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
    await _pump(tester, 1800);
    expect(find.text('Scores'), findsOneWidget);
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

  testWidgets('names every button on a wide bar', (tester) async {
    final opened = await _pump(tester, wide);

    for (final name in ['Scores', 'Setlists', 'Search', 'Import']) {
      await tester.tap(find.text(name));
    }
    await tester.tap(find.text('Bookmarks'));
    await tester.tap(find.text('Practice'));
    await tester.tap(find.text('More'));
    expect(find.text('Annotate'), findsOneWidget);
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

  testWidgets('drops to icons with tooltips on a narrow bar', (tester) async {
    await _pump(tester, 640);

    expect(find.text('Scores'), findsNothing);
    expect(find.byTooltip('Scores'), findsOneWidget);
    expect(find.byTooltip('Setlists'), findsOneWidget);
    expect(find.text('Annotate'), findsNothing);
    expect(find.byTooltip('Annotate'), findsOneWidget);
    expect(find.byTooltip('Practice tools'), findsOneWidget);
  });

  testWidgets('folds Search and Import away on the narrowest bar', (
    tester,
  ) async {
    await _pump(tester, 360);

    expect(find.byTooltip('Search'), findsNothing);
    expect(find.byTooltip('Import'), findsNothing);
    for (final name in ['Scores', 'Setlists', 'Annotate', 'More']) {
      expect(find.byTooltip(name), findsOneWidget);
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('keeps Search and Import where four icons fit', (tester) async {
    await _pump(tester, 640);

    expect(find.byTooltip('Search'), findsOneWidget);
    expect(find.byTooltip('Import'), findsOneWidget);
  });

  const names = [
    'Scores',
    'Setlists',
    'Search',
    'Import',
    'Annotate',
    'Bookmarks',
    'Practice',
    'More',
  ];

  /// The button [name] sits in.
  Finder button(String name) =>
      find.ancestor(of: find.text(name), matching: find.byType(ToolbarStack));

  testWidgets('buttons are alike in portrait and landscape', (tester) async {
    for (final (portrait, landscape) in [
      (744.0, 1133.0),
      (800.0, 1280.0),
      (1024.0, 1366.0),
    ]) {
      final sizes = <Size>{};
      for (final (w, h) in [(portrait, landscape), (landscape, portrait)]) {
        await _pump(tester, w, height: h);
        expect(find.byType(ToolbarPill), findsNothing);
        sizes.addAll([for (final n in names) tester.getSize(button(n))]);
        for (final icon in tester.widgetList<Icon>(
          find.descendant(
            of: find.byType(ToolbarStack),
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
      expect(sizes, hasLength(1));
      expect(sizes.single.height, 56);
    }
  });

  // Work Sans has no letters for these, and the test font that stands in
  // draws each as a wide box, so their widths mean nothing here.
  const otherScripts = {'ar', 'el', 'he', 'ja', 'ko', 'ru', 'uk', 'zh'};

  testWidgets('every language keeps its names on the smallest tablet', (
    tester,
  ) async {
    for (final locale in AppLocalizations.supportedLocales) {
      if (otherScripts.contains(locale.languageCode)) continue;
      await tester.pumpWidget(const SizedBox());
      await _pump(tester, 744, locale: locale);
      expect(find.byType(ToolbarStack), findsNWidgets(8), reason: '$locale');
      expect(tester.takeException(), isNull, reason: '$locale');
    }
  });

  testWidgets('a wide but short window keeps its names', (tester) async {
    await _pump(tester, wide, height: 500);

    expect(find.byType(ToolbarStack), findsNWidgets(8));
  });

  testWidgets('only an open menu draws the line', (tester) async {
    final metronome = Metronome();
    addTearDown(metronome.dispose);
    await _pump(tester, 820, metronome: metronome);
    metronome.toggle();
    await tester.pump();
    expect(find.byKey(ToolbarStack.lineKey), findsNothing);
    metronome.toggle();

    await _pump(tester, 820, openPop: ReaderPop.bookmarks);
    final line = find.byKey(ToolbarStack.lineKey);
    expect(
      find.descendant(of: button('Bookmarks'), matching: line),
      findsOneWidget,
    );
    expect(line, findsOneWidget);
  });

  testWidgets('named buttons take presses over their whole height', (
    tester,
  ) async {
    final opened = await _pump(tester, 820, openPop: ReaderPop.scores);
    final box = tester.getRect(button('Scores'));

    await tester.tapAt(box.topCenter + const Offset(0, 1));
    await tester.tapAt(box.bottomCenter - const Offset(0, 1));
    expect(opened, [ReaderPop.scores, ReaderPop.scores]);
  });

  for (final width in [744.0, 820.0, 1180.0]) {
    testWidgets('names sit under the icons at $width', (tester) async {
      final opened = await _pump(tester, width);

      expect(tester.getSize(find.byType(ReaderTopBar)).height, 57);
      for (final name in [
        'Scores',
        'Setlists',
        'Search',
        'Import',
        'Annotate',
        'Bookmarks',
        'Practice',
        'More',
      ]) {
        final text = tester.getRect(find.text(name));
        final button = tester.getRect(
          find.ancestor(
            of: find.text(name),
            matching: find.byType(ToolbarStack),
          ),
        );
        expect(button.expandToInclude(text), button, reason: name);
      }
      await tester.tap(find.text('Bookmarks'));
      expect(opened, [ReaderPop.bookmarks]);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('large text keeps the names inside the bar', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await _pump(tester, 1180);

    // The title's two lines overflow the bar at this size; the names don't.
    tester.takeException();
    expect(find.byType(ToolbarStack), findsNWidgets(8));
    expect(tester.getSize(find.byType(ReaderTopBar)).height, 57);
    for (final button in find.byType(ToolbarStack).evaluate()) {
      final at = find.byWidget(button.widget);
      final name = tester.getRect(
        find.descendant(of: at, matching: find.byType(Text)),
      );
      final box = tester.getRect(at);
      expect(box.expandToInclude(name), box);
    }
  });

  testWidgets('a phone on its side keeps plain icons', (tester) async {
    await _pump(tester, 900, height: 400);

    expect(find.byType(ToolbarStack), findsNothing);
    expect(find.byTooltip('Scores'), findsOneWidget);
  });

  testWidgets('a running tempo takes the icon\'s place over the name', (
    tester,
  ) async {
    final metronome = Metronome();
    addTearDown(metronome.dispose);
    await _pump(tester, 820, metronome: metronome);
    final before = tester.getRect(find.text('More'));

    metronome.toggle();
    await tester.pump();
    expect(find.text('120'), findsOneWidget);
    expect(find.text('Practice'), findsOneWidget);
    expect(tester.getRect(find.text('More')), before);
    metronome.toggle();
    await tester.pump();
  });

  testWidgets('every icon button is the same size', (tester) async {
    await _pump(tester, 640);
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

    for (final name in names) {
      expect(tester.getSize(find.byTooltip(name)), const Size(40, 40));
    }
    expect(find.byType(ToolbarDivider), findsNothing);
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
    await tester.tap(find.textContaining('2 OF 5'));
    await tester.tap(find.text(score.title));
    expect(opened, [ReaderPop.info, ReaderPop.info]);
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

    await tester.tap(find.text('Import'));
    expect(opened, [ReaderPop.import]);
    expect(find.byIcon(TablerIcons.music_plus), findsOneWidget);
    expect(find.byIcon(TablerIcons.plus), findsNothing);
  });

  testWidgets('sliding across the library buttons opens each menu', (
    tester,
  ) async {
    final opened = await _pump(tester, wide);

    final drag = await tester.startGesture(
      tester.getCenter(find.text('Scores')),
    );
    for (final name in ['Scores', 'Setlists', 'Search', 'Import']) {
      // Twice over each button: it only opens once.
      final at = tester.getCenter(find.text(name));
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
      tester.getCenter(find.text('Setlists')),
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
      tester.getCenter(find.text('Scores')),
    );
    await drag.moveBy(const Offset(30, 0));
    await drag.moveTo(tester.getCenter(find.text('Setlists')));
    await drag.up();
    await tester.pump();

    expect(opened, [ReaderPop.scores, ReaderPop.setlists]);
  });
}
