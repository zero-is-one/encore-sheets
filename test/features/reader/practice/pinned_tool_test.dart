import 'package:encore_sheets/features/reader/practice/pinned_tool.dart';
import 'package:encore_sheets/features/reader/practice/pinned_tool_card.dart';
import 'package:encore_sheets/features/reader/practice/pinned_tool_layer.dart';
import 'package:encore_sheets/features/reader/practice/practice_popover.dart';
import 'package:encore_sheets/features/reader/practice/practice_tools.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../../../helpers/localized_app.dart';

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);
  tearDown(PinnedTool.shared.reset);

  late PracticeTools tools;
  late List<PracticeTool> opened;
  late int pageTaps;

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
    expect(PinnedTool.shared.tool, PracticeTool.metronome);
    expect(closed, isTrue);
    expect(find.byTooltip('Take off the page'), findsOneWidget);
  });

  testWidgets('taps beside the card reach the page, taps on it do not', (
    tester,
  ) async {
    PinnedTool.shared.toggle(PracticeTool.metronome);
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
    PinnedTool.shared.toggle(PracticeTool.metronome);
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
    PinnedTool.shared.toggle(PracticeTool.metronome);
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

  testWidgets('every tool it takes lays out, and opens whole', (tester) async {
    for (final t in PracticeTool.values.where(PinnedTool.takes)) {
      PinnedTool.shared
        ..reset()
        ..toggle(t);
      await pump(tester, layer());
      expect(find.byType(PinnedToolCard), findsOneWidget, reason: t.name);
    }
    PinnedTool.shared
      ..reset()
      ..toggle(PracticeTool.metronome);
    await pump(tester, layer());
    await tester.tap(find.byTooltip('Open the whole tool'));
    expect(opened, [PracticeTool.metronome]);
    // Not beside the popover showing the same tool.
    await pump(tester, layer(hidden: PracticeTool.metronome));
    expect(find.byType(PinnedToolCard), findsNothing);
  });
}
