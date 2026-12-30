import 'package:encore_sheets/core/theme/encore_colors.dart';
import 'package:encore_sheets/features/reader/annotation/ink/ink_model.dart';
import 'package:encore_sheets/features/reader/annotation/layers/score_layers.dart';
import 'package:encore_sheets/features/reader/find/find_bar.dart';
import 'package:encore_sheets/features/reader/find/score_search.dart';
import 'package:encore_sheets/features/reader/marks/score_marks.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../../../helpers/localized_app.dart';

final _text = ScoreTextIndex([
  (page: 0, text: 'Minuet I', at: const Rect.fromLTWH(0.36, 0.06, 0.28, 0.04)),
  (page: 1, text: 'Fine', at: const Rect.fromLTWH(0.82, 0.88, 0.1, 0.035)),
  (
    page: 3,
    text: 'Da capo al Fine',
    at: const Rect.fromLTWH(0.66, 0.9, 0.26, 0.035),
  ),
]);

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  test('finds text, annotations and bookmarks, in page order', () {
    final marks = ScoreMarks.of(1);
    final hits = findInScore('minuet', marks, text: _text);
    expect(
      hits.map((h) => h.page),
      orderedEquals([...hits.map((h) => h.page)]..sort()),
    );
    expect(hits.any((h) => h.source == FindSource.bookmark), isTrue);
    expect(hits.any((h) => h.source == FindSource.text), isTrue);
    expect(findInScore('  ', marks), isEmpty);
  });

  group('annotations', () {
    late ScoreInk ink;

    setUp(() {
      ScoreInk.clearCache();
      ink = ScoreInk.of(1)..pages.clear();
    });
    tearDown(ScoreInk.clearCache);

    void add(InkKind kind, String text, {int? layer}) =>
        (ink.pages[0] ??= []).add(
          InkItem(
            kind: kind,
            layer: layer ?? ink.layers.first.id,
            color: const Color(0xFF000000),
            width: 20,
            points: const [Offset(0.5, 0.5)],
            text: text,
          ),
        );

    List<String> found(String q) => [
      for (final h in findInScore(q, ScoreMarks.empty(1), ink: ink)) h.snippet,
    ];

    test('are found by the words they show, not by what names a stamp', () {
      add(InkKind.stamp, 'smufl:dynamicForte');
      add(InkKind.stamp, 'icon:eyeglass');
      add(InkKind.stamp, 'text:sans,box:Tpt solo');
      add(InkKind.stamp, 'box:A');
      add(InkKind.stamp, 'forte');
      add(InkKind.text, 'Forte here');
      expect(found('forte'), ['forte', 'Forte here']);
      expect(found('solo'), ['Tpt solo']);
      expect(found('a'), ['A']);
      expect(found('glass'), isEmpty);
      expect(found('box'), isEmpty);
    });

    test("on a deleted layer aren't found, as they don't show", () {
      final layer = ink.layers.first;
      add(InkKind.text, 'Breathe');
      add(InkKind.text, 'Breathe later', layer: 987654);
      expect(found('breathe'), ['Breathe']);
      // Hidden is still there.
      layer.visible = false;
      addTearDown(() => layer.visible = true);
      expect(found('breathe'), ['Breathe']);
    });
  });

  testWidgets('typing lists matches; next steps through them', (tester) async {
    FindHit? hit;
    await tester.pumpWidget(
      LocalizedApp(
        home: Scaffold(
          body: Center(
            child: FindBar(
              search: (q) => findInScore(q, ScoreMarks.of(1), text: _text),
              onHit: (h) => hit = h,
              onClose: () {},
            ),
          ),
        ),
      ),
    );
    await tester.enterText(find.byType(TextField), 'fine');
    await tester.pump();
    expect(find.text('2 found'), findsOneWidget);
    await tester.tap(find.byTooltip('Next'));
    await tester.pump();
    expect(find.text('1 of 2'), findsOneWidget);
    expect(hit?.page, 1);
  });

  testWidgets('takes focus from the reader when it opens', (tester) async {
    await tester.pumpWidget(
      LocalizedApp(
        home: Scaffold(
          // As in the reader, which holds focus for its keys and pedals.
          body: Focus(
            autofocus: true,
            child: Center(
              child: FindBar(search: (_) => [], onHit: (_) {}, onClose: () {}),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    final field = tester.widget<TextField>(find.byType(TextField));
    expect(field.focusNode!.hasFocus, isTrue);
  });
  testWidgets('setlist matches keep their occurrence as results arrive', (
    tester,
  ) async {
    final selected = <int?>[];
    var all = true;
    var ready = 1;
    Widget build() => LocalizedApp(
      home: Scaffold(
        body: FindBar(
          entire: all,
          revision: ready,
          onScope: (v) => all = v,
          search: (q) => [
            for (final i in [if (all && ready > 1) 0, 1])
              ...findInScore(
                q,
                ScoreMarks.of(1),
                text: _text,
                piece: i,
                title: 'Study',
              ),
          ],
          onHit: (h) => selected.add(h.piece),
          onClose: () {},
        ),
      ),
    );
    await tester.pumpWidget(build());
    await tester.enterText(find.byType(TextField), 'Da capo al Fine');
    await tester.pump();
    await tester.tap(find.byTooltip('Next'));
    await tester.pump();
    ready++;
    await tester.pumpWidget(build());
    expect(find.text('2 of 2'), findsOneWidget);
    await tester.tap(find.byTooltip('Previous'));
    await tester.pump();
    expect(selected, [1, 0]);
    await tester.tap(find.text('Current piece'));
    await tester.pumpWidget(build());
    expect(all, isFalse);
    expect(find.textContaining('Study'), findsOneWidget);
  });

  testWidgets('the chosen scope is amber', (tester) async {
    await tester.pumpWidget(
      LocalizedApp(
        home: Scaffold(
          body: FindBar(
            entire: true,
            search: (_) => const [],
            onHit: (_) {},
            onClose: () {},
          ),
        ),
      ),
    );
    final chip = tester.widget<ChoiceChip>(
      find.widgetWithText(ChoiceChip, 'Entire setlist'),
    );
    expect(chip.selected, isTrue);
    expect(chip.selectedColor, EncoreColors.amber);
  });
}
