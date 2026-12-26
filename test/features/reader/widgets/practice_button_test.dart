import 'dart:async';

import 'package:encore_sheets/core/widgets/top_bar_icons.dart';
import 'package:encore_sheets/features/reader/practice/practice_tools.dart';
import 'package:encore_sheets/features/reader/widgets/practice_button.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../../../helpers/localized_app.dart';

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  Future<PracticeTools> pump(WidgetTester tester, {VoidCallback? onTap}) async {
    final tools = PracticeTools();
    addTearDown(tools.dispose);
    await tester.pumpWidget(
      LocalizedApp(
        home: Scaffold(
          body: Center(
            child: PracticeButton(
              metronome: tools.metronome,
              tools: tools,
              active: false,
              onTap: onTap ?? () {},
            ),
          ),
        ),
      ),
    );
    return tools;
  }

  testWidgets('shows the selected tool, or the running one', (tester) async {
    final tools = await pump(tester);
    expect(find.byIcon(TopBarIcons.metronome), findsOneWidget);
    expect(tester.getSize(find.byType(PracticeButton)), const Size(48, 56));

    tools.select(PracticeTool.tone);
    await tester.pump();
    expect(find.byIcon(TopBarIcons.tone), findsOneWidget);

    // The tone playing shows its note.
    tools.toggleTone();
    await tester.pump();
    expect(find.text('A4'), findsOneWidget);

    // Picking an idle tool keeps showing the one that runs.
    tools.select(PracticeTool.tuner);
    await tester.pump();
    expect(find.text('A4'), findsOneWidget);

    tools.toggleTone();
    await tester.pump();
    expect(find.byIcon(TopBarIcons.tuner), findsOneWidget);
  });

  testWidgets('the metronome shows its tempo; the track its icon', (
    tester,
  ) async {
    final tools = await pump(tester);
    tools.toggleTrack();
    await tester.pump();
    expect(find.byIcon(TopBarIcons.audio), findsOneWidget);

    // The last tool started wins while both run.
    tools.metronome.toggle();
    await tester.pump();
    expect(find.text('120'), findsOneWidget);

    tools.metronome.toggle();
    tools.toggleTrack();
    await tester.pump();
    expect(find.byIcon(TopBarIcons.metronome), findsOneWidget);
  });

  testWidgets('recording blinks a red record icon', (tester) async {
    final tools = await pump(tester);
    unawaited(tools.audio.toggleRecording());
    await tester.pump();
    expect(find.byIcon(TablerIcons.player_record_filled), findsOneWidget);
    expect(find.byTooltip('Practice tools · Recording 0:00'), findsOneWidget);
    unawaited(tools.audio.toggleRecording());
    await tester.pump();
    expect(find.byIcon(TopBarIcons.metronome), findsOneWidget);
  });

  testWidgets('a tap opens the popover on the running tool', (tester) async {
    var taps = 0;
    final tools = await pump(tester, onTap: () => taps++);
    tools
      ..toggleTone()
      ..select(PracticeTool.audio);
    await tester.pump();
    await tester.tap(find.byType(PracticeButton));
    expect(taps, 1);
    expect(tools.selected, PracticeTool.tone);
    tools.toggleTone();
  });
}
