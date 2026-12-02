import 'package:encore_sheets/features/reader/practice/practice_popover.dart';
import 'package:encore_sheets/features/reader/practice/practice_tools.dart';
import 'package:flutter/services.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../../../helpers/localized_app.dart';

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  Future<PracticeTools> pump(WidgetTester tester) async {
    // The test font's wide glyphs overflow the popover's narrow rows.
    final onError = FlutterError.onError;
    FlutterError.onError = (details) {
      if (!details.toString().contains('overflowed')) onError?.call(details);
    };
    addTearDown(() => FlutterError.onError = onError);
    tester.view.physicalSize = const Size(1200, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final tools = PracticeTools();
    addTearDown(tools.dispose);
    await tester.pumpWidget(
      LocalizedApp(
        home: Scaffold(
          body: Align(
            alignment: Alignment.topCenter,
            child: PracticePopover(tools: tools),
          ),
        ),
      ),
    );
    return tools;
  }

  testWidgets('the Track rail item opens the track panel', (tester) async {
    final tools = await pump(tester);
    expect(find.text('Gould 1981'), findsNothing);
    await tester.tap(find.byIcon(TablerIcons.headphones));
    await tester.pump();
    expect(find.text('TRACK'), findsOneWidget);
    expect(find.text('Gould 1981'), findsOneWidget);
    expect(find.text('0:00 / 3:05'), findsOneWidget);
    expect(find.text('Record page cues'), findsOneWidget);

    // Space plays and pauses while the panel has focus.
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    expect(tools.trackPlaying, isTrue);
    await tester.pump(const Duration(seconds: 2));
    expect(tools.track.position, greaterThan(Duration.zero));
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    expect(tools.trackPlaying, isFalse);

    // Speed stepper.
    await tester.tap(find.byIcon(TablerIcons.plus).first);
    await tester.pump();
    expect(find.text('1.05×'), findsOneWidget);
  });

  testWidgets('Tuner and Tone are separate tools', (tester) async {
    final tools = await pump(tester);
    await tester.tap(find.byIcon(TablerIcons.gauge));
    await tester.pump();
    expect(find.text('TUNER'), findsOneWidget);
    expect(find.text('Start tuner'), findsOneWidget);
    expect(find.text('Play tone'), findsNothing);
    // The rail picks the top bar's tool too.
    expect(tools.selected, PracticeTool.tuner);

    await tester.tap(find.byIcon(TablerIcons.wave_sine));
    await tester.pump();
    expect(find.text('TONE'), findsOneWidget);
    await tester.tap(find.text('Play tone'));
    await tester.pump();
    expect(tools.tonePlaying, isTrue);

    // The tone keeps playing on another tool.
    await tester.tap(find.byIcon(TablerIcons.metronome));
    await tester.pump();
    expect(tools.tonePlaying, isTrue);
    tools.toggleTone();
  });

  testWidgets('with no track it offers to link one', (tester) async {
    final tools = await pump(tester);
    tools.track.unlink();
    await tester.tap(find.byIcon(TablerIcons.headphones));
    await tester.pump();
    expect(find.text('No track linked'), findsOneWidget);
    await tester.tap(find.text('Link a recording…'));
    await tester.pump();
    expect(find.text('Gould 1981'), findsOneWidget);
  });
}
