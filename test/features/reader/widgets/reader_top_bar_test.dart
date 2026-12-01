import 'package:encore_sheets/core/sample_data/sample_library.dart';
import 'package:encore_sheets/features/reader/practice/metronome.dart';
import 'package:encore_sheets/features/reader/reader_models.dart';
import 'package:encore_sheets/features/reader/widgets/reader_title_block.dart';
import 'package:encore_sheets/features/reader/widgets/reader_top_bar.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../../../helpers/localized_app.dart';

Future<List<ReaderPop>> _pump(
  WidgetTester tester,
  double width, {
  Metronome? metronome,
  Setlist? setlist,
  Score? score,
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
            openPop: null,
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
    final opened = await _pump(tester, 1280);

    await tester.tap(find.text('Scores'));
    await tester.tap(find.text('Setlists'));
    await tester.tap(find.byTooltip('Import'));
    expect(opened, [ReaderPop.scores, ReaderPop.setlists, ReaderPop.import]);
    // Icon-only actions are named by tooltips.
    expect(find.byTooltip('Practice tools'), findsOneWidget);
    expect(find.byTooltip('Annotate'), findsOneWidget);
  });

  testWidgets('drops to icons with tooltips on a narrow bar', (tester) async {
    await _pump(tester, 640);

    expect(find.text('Scores'), findsNothing);
    expect(find.byTooltip('Scores'), findsOneWidget);
    expect(find.byTooltip('Setlists'), findsOneWidget);
  });

  testWidgets('a running metronome shows its tempo without moving buttons', (
    tester,
  ) async {
    final metronome = Metronome();
    addTearDown(metronome.dispose);
    final opened = await _pump(tester, 1200, metronome: metronome);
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
    final opened = await _pump(tester, 1200, setlist: setlist, score: score);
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
}
