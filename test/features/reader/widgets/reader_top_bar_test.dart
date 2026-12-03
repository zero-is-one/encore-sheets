import 'package:encore_sheets/core/sample_data/sample_library.dart';
import 'package:encore_sheets/core/theme/encore_colors.dart';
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
}) async {
  tester.view.physicalSize = Size(width, 1000);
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

  testWidgets('names Scores and Setlists on a tablet-wide bar', (tester) async {
    // The test font is far wider than Inter: labels that fit a 1280px
    // tablet bar in the app need about 1430px here.
    final opened = await _pump(tester, 1440);

    await tester.tap(find.text('Scores'));
    await tester.tap(find.text('Setlists'));
    await tester.tap(find.byTooltip('Search'));
    await tester.tap(find.byTooltip('Import'));
    expect(opened, [
      ReaderPop.scores,
      ReaderPop.setlists,
      ReaderPop.search,
      ReaderPop.import,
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

    expect(find.text('108'), findsOneWidget);
    expect(find.byTooltip('Practice tools · 108 BPM'), findsOneWidget);
    expect([at('Annotate'), at('Bookmarks'), at('More')], before);
    await tester.tap(find.text('108'));
    expect(opened, [ReaderPop.practice]);

    metronome.toggle();
    await tester.pump();
    expect(find.text('108'), findsNothing);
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
      find.descendant(of: block, matching: find.byType(InkWell)),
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
      find.descendant(of: block, matching: find.byType(InkWell)),
      findsOneWidget,
    );
    await tester.tap(find.text(sampleScores.first.title));
    expect(opened, [ReaderPop.info]);
  });

  testWidgets('names Annotate and Practice on a wide bar', (tester) async {
    final metronome = Metronome();
    addTearDown(metronome.dispose);
    final opened = await _pump(tester, 1800, metronome: metronome);

    await tester.tap(find.text('Practice'));
    expect(opened, [ReaderPop.practice]);
    expect(find.text('Annotate'), findsOneWidget);
    expect(find.byIcon(TablerIcons.metronome), findsOneWidget);
    // Bookmarks and the tools menu stay icons.
    expect(find.byTooltip('Bookmarks'), findsOneWidget);
    expect(find.byTooltip('More'), findsOneWidget);

    // The tempo takes the label's place without moving anything.
    Rect more() => tester.getRect(find.byTooltip('More'));
    final before = [tester.getRect(find.text('Annotate')), more()];
    metronome.toggle();
    await tester.pump();
    expect(find.text('108'), findsOneWidget);
    expect([tester.getRect(find.text('Annotate')), more()], before);
    metronome.toggle();
    await tester.pump();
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

  testWidgets('a divider splits places from an icon-only Import', (
    tester,
  ) async {
    await _pump(tester, 640);
    Rect at(String tooltip) => tester.getRect(find.byTooltip(tooltip));
    final dividers = tester
        .widgetList(find.byType(ToolbarDivider))
        .map((d) => tester.getRect(find.byWidget(d)).center.dx)
        .toList();

    expect(dividers, hasLength(1));
    expect(
      dividers[0],
      inExclusiveRange(at('Setlists').right, at('Import').left),
    );
  });

  testWidgets('names Import as a bare action on a wide bar', (tester) async {
    final opened = await _pump(tester, 1800);

    await tester.tap(find.text('Import'));
    expect(opened, [ReaderPop.import]);
    expect(find.byIcon(TablerIcons.plus), findsOneWidget);
    expect(find.byIcon(TablerIcons.square_rounded_plus_filled), findsNothing);
    // The named "+ Import" needs no divider.
    expect(find.byType(ToolbarDivider), findsNothing);
  });
}
