import 'package:encore_sheets/features/reader/marks/score_marks.dart';
import 'package:encore_sheets/features/reader/practice/notes/pinned_notes.dart';
import 'package:encore_sheets/features/reader/practice/pinned_tool_card.dart';
import 'package:encore_sheets/features/reader/practice/pinned_tool_layer.dart';
import 'package:encore_sheets/features/reader/practice/pinned_tools.dart';
import 'package:encore_sheets/features/reader/practice/practice_popover.dart';
import 'package:encore_sheets/features/reader/practice/practice_tools.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../../../helpers/localized_app.dart';

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);
  tearDown(PinnedTools.shared.reset);

  late PracticeTools tools;
  late List<PracticeTool> opened;
  late int pageTaps;
  late ScoreMarks marks;
  late int page;

  Future<void> pump(WidgetTester tester, Widget child) async {
    // The test font's wide glyphs overflow the narrow rows.
    final onError = FlutterError.onError;
    FlutterError.onError = (details) {
      if (!details.toString().contains('overflowed')) onError?.call(details);
    };
    addTearDown(() => FlutterError.onError = onError);
    tester.view.physicalSize = const Size(1000, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(LocalizedApp(home: Scaffold(body: child)));
    await tester.pump();
  }

  setUp(() {
    tools = PracticeTools();
    addTearDown(tools.dispose);
    opened = [];
    pageTaps = 0;
    marks = ScoreMarks.empty(1);
    page = 0;
  });

  Widget layer({PracticeTool? hidden}) => Stack(
    children: [
      Positioned.fill(
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => pageTaps++,
        ),
      ),
      Positioned.fill(
        child: PinnedToolLayer(
          tools: tools,
          notes: PinnedNotes(marks: marks, page: page, lastPage: page),
          insets: const EdgeInsets.fromLTRB(12, 62, 12, 76),
          hidden: hidden,
          onOpen: opened.add,
        ),
      ),
    ],
  );

  testWidgets('the pin puts the tool on the page and closes the popover', (
    tester,
  ) async {
    var closed = false;
    await pump(
      tester,
      Align(
        alignment: Alignment.topCenter,
        child: PracticePopover(
          tools: tools,
          notes: const Text('The notes'),
          onPinned: () => closed = true,
        ),
      ),
    );
    await tester.tap(find.byTooltip('Keep on the page'));
    await tester.pump();
    expect(PinnedTools.shared.tools, [PracticeTool.metronome]);
    expect(closed, isTrue);
    expect(find.byTooltip('Take off the page'), findsOneWidget);
  });

  testWidgets('taps beside the card reach the page, taps on it do not', (
    tester,
  ) async {
    PinnedTools.shared.toggle(PracticeTool.metronome);
    await pump(tester, layer());
    final card = tester.getRect(find.byType(PinnedToolCard));
    expect(card.top, 62);
    expect(card.right, 1000 - 12);
    await tester.tapAt(const Offset(100, 400));
    expect(pageTaps, 1);
    await tester.tapAt(card.bottomCenter - const Offset(0, 3));
    expect(pageTaps, 1);
  });

  testWidgets('it drags, and stays clear of the controls', (tester) async {
    PinnedTools.shared.toggle(PracticeTool.metronome);
    await pump(tester, layer());
    final card = find.byType(PinnedToolCard);
    final before = tester.getRect(card);
    final grip = before.topLeft + const Offset(12, 14);
    await tester.dragFrom(grip, const Offset(-300, 200));
    await tester.pump();
    final after = tester.getRect(card);
    expect(after.left, closeTo(before.left - 300, 25));
    expect(after.top, closeTo(before.top + 200, 25));
    await tester.dragFrom(
      after.topLeft + const Offset(12, 14),
      const Offset(-2000, 2000),
    );
    await tester.pump();
    expect(tester.getRect(card).left, 12);
    expect(tester.getRect(card).bottom, 800 - 76);
  });

  testWidgets('taking it off leaves the tool running', (tester) async {
    PinnedTools.shared.toggle(PracticeTool.metronome);
    await pump(tester, layer());
    tools.metronome.toggle();
    await tester.pump();
    await tester.tap(find.byTooltip('Take off the page'));
    await tester.pump();
    expect(find.byType(PinnedToolCard), findsNothing);
    expect(tools.metronome.running, isTrue);
    tools.metronome.toggle();
    await tester.pump();
  });

  testWidgets('every tool lays out, and opens whole', (tester) async {
    for (final t in PracticeTool.values) {
      PinnedTools.shared
        ..reset()
        ..toggle(t);
      await pump(tester, layer());
      expect(find.byType(PinnedToolCard), findsOneWidget, reason: t.name);
    }
    PinnedTools.shared
      ..reset()
      ..toggle(PracticeTool.metronome);
    await pump(tester, layer());
    await tester.tap(find.byTooltip('Open the whole tool'));
    expect(opened, [PracticeTool.metronome]);
    // Not beside the popover showing the same tool.
    await pump(tester, layer(hidden: PracticeTool.metronome));
    expect(find.byType(PinnedToolCard).hitTestable(), findsNothing);
  });

  Finder cardOf(PracticeTool t) =>
      find.byWidgetPredicate((w) => w is PinnedToolCard && w.tool == t);

  void expectApart(WidgetTester tester) {
    final rects = [
      for (final t in PinnedTools.shared.tools) tester.getRect(cardOf(t)),
    ];
    for (final (i, a) in rects.indexed) {
      for (final b in rects.skip(i + 1)) {
        expect(a.overlaps(b), isFalse, reason: '$a over $b');
      }
    }
  }

  testWidgets('all the tools fit side by side, clear of the controls', (
    tester,
  ) async {
    PracticeTool.values.forEach(PinnedTools.shared.toggle);
    await pump(tester, layer());
    expect(find.byType(PinnedToolCard), findsNWidgets(5));
    expectApart(tester);
    for (final t in PracticeTool.values) {
      final r = tester.getRect(cardOf(t));
      expect(r.top, greaterThanOrEqualTo(62), reason: t.name);
      expect(r.bottom, lessThanOrEqualTo(800 - 76), reason: t.name);
    }
  });

  testWidgets('dragging one leaves the others where they are', (tester) async {
    PinnedTools.shared
      ..toggle(PracticeTool.metronome)
      ..toggle(PracticeTool.tone)
      ..toggle(PracticeTool.audio);
    await pump(tester, layer());
    final metronome = tester.getRect(cardOf(PracticeTool.metronome));
    final tone = tester.getRect(cardOf(PracticeTool.tone));
    final audio = tester.getRect(cardOf(PracticeTool.audio));
    await tester.dragFrom(
      metronome.topLeft + const Offset(12, 14),
      const Offset(-400, 100),
    );
    await tester.pump();
    expect(
      tester.getRect(cardOf(PracticeTool.metronome)).left,
      closeTo(metronome.left - 400, 25),
    );
    expect(
      tester.getTopLeft(cardOf(PracticeTool.tone)),
      offsetMoreOrLessEquals(tone.topLeft, epsilon: 0.1),
    );
    expect(
      tester.getTopLeft(cardOf(PracticeTool.audio)),
      offsetMoreOrLessEquals(audio.topLeft, epsilon: 0.1),
    );
    // A new one takes the free spot.
    PinnedTools.shared.toggle(PracticeTool.tuner);
    await tester.pump();
    expectApart(tester);
  });

  testWidgets('taking one off leaves the rest on', (tester) async {
    PinnedTools.shared
      ..toggle(PracticeTool.metronome)
      ..toggle(PracticeTool.tone);
    await pump(tester, layer());
    await tester.tap(find.byTooltip('Take off the page').first);
    await tester.pump();
    expect(PinnedTools.shared.tools, [PracticeTool.tone]);
  });

  testWidgets('the notes card follows the page and opens Notes', (
    tester,
  ) async {
    marks.notes.addAll([
      PracticeNote(text: 'Page one', page: 0),
      PracticeNote(text: 'Page two', page: 1),
      PracticeNote(text: 'Everywhere'),
    ]);
    PinnedTools.shared.toggle(PracticeTool.notes);
    await pump(tester, layer());
    expect(find.text('Page one'), findsOneWidget);
    expect(find.text('Page two'), findsNothing);
    expect(find.text('Everywhere'), findsOneWidget);
    page = 1;
    await pump(tester, layer());
    expect(find.text('Page one'), findsNothing);
    await tester.tap(find.text('Page two'));
    expect(opened, [PracticeTool.notes]);
  });

  testWidgets('long notes scroll, on a small screen too', (tester) async {
    marks.notes.add(PracticeNote(text: 'Slowly here. ' * 80, page: 0));
    PinnedTools.shared.toggle(PracticeTool.notes);
    await pump(tester, layer());
    final card = find.byType(PinnedToolCard);
    final before = tester.getRect(card);
    expect(before.height, lessThan(320));
    final note = tester.getTopLeft(find.byType(PinnedNotes));
    await tester.dragFrom(before.center, const Offset(0, -80));
    await tester.pump();
    expect(tester.getTopLeft(find.byType(PinnedNotes)).dy, lessThan(note.dy));
    expect(tester.getRect(card), before);
    tester.view.physicalSize = const Size(700, 340);
    await tester.pump();
    expect(tester.getRect(card).bottom, lessThanOrEqualTo(340 - 76));
  });
}
