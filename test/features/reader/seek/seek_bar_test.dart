import 'package:encore_sheets/features/reader/reader_models.dart';
import 'package:encore_sheets/features/reader/seek/seek_pages.dart';
import 'package:encore_sheets/features/reader/seek/seek_track.dart';
import 'package:encore_sheets/features/reader/widgets/seek_bar.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../../../helpers/localized_app.dart';

Future<List<int>> _pump(
  WidgetTester tester, {
  required int page,
  bool magnifier = true,
  List<SeekSection> Function()? gridSections,
}) async {
  final seeks = <int>[];
  await tester.pumpWidget(
    LocalizedApp(
      home: Scaffold(
        body: Center(
          child: SeekBar(
            pages: SeekPages(
              count: 40,
              gridSections: gridSections,
              page: page,
              pageAt: (i) => (document: null, page: i, score: 0),
              onSeek: seeks.add,
            ),
            twoUp: false,
            paper: Paper.white,
            magnifier: magnifier,
            onGrid: () {},
          ),
        ),
      ),
    ),
  );
  return seeks;
}

void main() {
  setUp(() => GoogleFonts.config.allowRuntimeFetching = false);

  testWidgets('turning pages leaves the grid headings unevaluated', (
    tester,
  ) async {
    var calls = 0;
    List<SeekSection> headings() {
      calls++;
      return [(start: 0, title: 'First')];
    }

    await _pump(tester, page: 0, gridSections: headings);
    await _pump(tester, page: 1, gridSections: headings);
    expect(calls, 0);
    final pages = tester.widget<SeekBar>(find.byType(SeekBar)).pages;
    expect(pages.gridSections!().single.title, 'First');
    expect(calls, 1);
  });

  testWidgets('screen readers step the track as a slider', (tester) async {
    final handle = tester.ensureSemantics();
    final seeks = await _pump(tester, page: 4);

    final slider = find.bySemanticsLabel('Go to page');
    expect(
      tester.getSemantics(slider),
      matchesSemantics(
        isSlider: true,
        label: 'Go to page',
        value: 'Page 5 of 40',
        increasedValue: 'Page 6 of 40',
        decreasedValue: 'Page 4 of 40',
        hasIncreaseAction: true,
        hasDecreaseAction: true,
        isFocusable: true,
        hasFocusAction: true,
      ),
    );
    final node = find.semantics.byLabel('Go to page');
    tester.semantics.increase(node);
    tester.semantics.decrease(node);
    expect(seeks, [5, 3]);
    handle.dispose();
  });

  testWidgets('arrow keys move it once focused', (tester) async {
    final seeks = await _pump(tester, page: 4);
    Focus.of(tester.element(find.byType(SeekTrack))).requestFocus();
    await tester.pump();

    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    expect(seeks, [5, 3]);
  });

  for (final magnifier in [true, false]) {
    testWidgets('holding still zooms in: $magnifier', (tester) async {
      await _pump(tester, page: 4, magnifier: magnifier);
      SeekTrack track() => tester.widget(find.byType(SeekTrack));
      expect(track().scrub.magnified, isFalse);
      final g = await tester.startGesture(
        tester.getCenter(find.byType(SeekTrack)),
      );
      await tester.pump(const Duration(milliseconds: 400));
      expect(track().scrub.magnified, magnifier);
      await g.up();
      await tester.pump();
    });
  }

  testWidgets('the grid button is at least 44 x 44', (tester) async {
    await _pump(tester, page: 0);
    final size = tester.getSize(find.byTooltip('All pages'));
    expect(size.width, greaterThanOrEqualTo(44));
    expect(size.height, greaterThanOrEqualTo(44));
  });
}
