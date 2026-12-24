import 'package:encore_sheets/core/window_mode.dart';
import 'package:encore_sheets/features/reader/practice/instrument_key.dart';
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
            child: PracticePopover(
              tools: tools,
              notes: const Text('The notes'),
            ),
          ),
        ),
      ),
    );
    return tools;
  }

  testWidgets('the Audio rail item plays tracks and takes', (tester) async {
    final tools = await pump(tester);
    expect(find.text('Gould 1981'), findsNothing);
    await tester.tap(find.byIcon(TablerIcons.headphones));
    await tester.pump();
    expect(find.text('AUDIO'), findsOneWidget);
    // The player and the list both name the loaded track.
    expect(find.text('Gould 1981'), findsNWidgets(2));
    expect(find.text('Track · 1 of 4'), findsOneWidget);
    expect(find.text('Record a take'), findsOneWidget);
    expect(find.text('Add a track'), findsOneWidget);

    // Space plays and pauses while the panel has focus.
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    expect(tools.trackPlaying, isTrue);
    await tester.pump(const Duration(seconds: 2));
    expect(tools.track.position, greaterThan(Duration.zero));
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    expect(tools.trackPlaying, isFalse);

    // A take from the list loads into the same player.
    await tester.tap(find.text('Take 2'));
    await tester.pump();
    expect(find.text('Your take · 3 of 4'), findsOneWidget);
    expect(tools.track.name, 'Take 2');

    // Pitch and speed opens as a pop-out.
    await tester.tap(find.text('Pitch and speed'));
    await tester.pump();
    expect(find.text('Semitones'), findsOneWidget);
    await tester.tap(find.text('¾×'));
    await tester.pump();
    expect(tools.track.speed, 0.75);
    expect(find.text('75% · ±0'), findsOneWidget);
  });

  testWidgets('recording sits beside adding a track', (tester) async {
    final tools = await pump(tester);
    await tester.tap(find.byIcon(TablerIcons.headphones));
    await tester.pump();
    await tester.tap(find.text('Record a take'));
    await tester.pump();
    expect(tools.audio.recording, isNotNull);
    expect(find.text('0:00 · Stop'), findsOneWidget);
    await tester.tap(find.text('0:00 · Stop'));
    await tester.pump();
    expect(tools.audio.recording, isNull);
    expect(find.text('Take 4'), findsOneWidget);
  });

  testWidgets('a score window only plays the audio', (tester) async {
    WindowMode.scoreWindow = true;
    addTearDown(() => WindowMode.scoreWindow = false);
    final tools = await pump(tester);
    await tester.tap(find.byIcon(TablerIcons.headphones));
    await tester.pump();
    expect(find.text('Record a take'), findsNothing);
    expect(find.text('Add a track'), findsNothing);
    expect(find.byIcon(TablerIcons.dots), findsNothing);
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    expect(tools.trackPlaying, isTrue);
    await tester.sendKeyEvent(LogicalKeyboardKey.space);

    // Nor by a pedal or a button.
    expect(await tools.audio.toggleRecording(), isFalse);
    expect(tools.audio.recording, isNull);
    final take = tools.audio.sources.firstWhere((s) => s.take != null);
    expect(tools.audio.removeFromScore(take), isNull);
    expect(tools.audio.takes, contains(take.take));
  });

  testWidgets('Tuner and Tone are separate tools', (tester) async {
    final tools = await pump(tester);
    await tester.tap(find.byIcon(TablerIcons.gauge));
    await tester.pump();
    expect(find.text('TUNER'), findsOneWidget);
    expect(find.text('Start tuner'), findsOneWidget);
    expect(find.text('Play tone'), findsNothing);
    // Nothing heard: gray, not "in tune".
    expect(find.text('Microphone off'), findsOneWidget);
    expect(find.textContaining('in tune'), findsNothing);
    // The rail picks the top bar's tool too.
    expect(tools.selected, PracticeTool.tuner);

    // Listening: still gray until a note is heard.
    tools.listening = true;
    tools.metronome.setBpm(100); // Any change rebuilds the panel.
    await tester.pump();
    expect(find.text('Listening…'), findsOneWidget);
    expect(find.textContaining('in tune'), findsNothing);
    tools
      ..heardHz = 440
      ..heardMidi = 69
      ..metronome.setBpm(101);
    await tester.pump();
    expect(find.text('+0 cents · in tune'), findsOneWidget);
    tools.listening = false;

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

  testWidgets('Instrument in names notes as the player’s music does', (
    tester,
  ) async {
    addTearDown(() => instrumentKey.value = 0);
    final tools = await pump(tester);
    tools
      ..select(PracticeTool.tuner)
      ..listening = true
      ..heardHz = 261.63
      ..heardMidi = 60
      ..metronome.setBpm(101);
    await tester.pump();
    expect(find.text('Instrument in C'), findsOneWidget);
    expect(find.text('C'), findsOneWidget);
    expect(find.textContaining('Sounds'), findsNothing);

    // Down past C: B, then B♭.
    for (var i = 0; i < 2; i++) {
      await tester.tap(find.byTooltip('Lower instrument key'));
      await tester.pump();
    }
    expect(find.text('Instrument in B♭'), findsOneWidget);
    expect(find.text('D4'), findsOneWidget);
    expect(find.text('Sounds C4'), findsOneWidget);
    expect(find.text('+0 cents · in tune'), findsOneWidget);
    tools.listening = false;

    tools
      ..select(PracticeTool.tone)
      ..setToneNote(2);
    await tester.pump();
    expect(find.text('Instrument in B♭'), findsOneWidget);
    expect(find.text('D4'), findsOneWidget);
    expect(find.text('Sounds C4 · 261.6 Hz'), findsOneWidget);
    await tester.tap(find.byTooltip('Raise instrument key'));
    await tester.pump();
    expect(find.text('Instrument in B'), findsOneWidget);
  });

  testWidgets('with nothing on the score, a track comes from the library', (
    tester,
  ) async {
    final tools = await pump(tester);
    final a = tools.audio;
    for (final s in a.sources) {
      a.removeFromScore(s);
    }
    await tester.tap(find.byIcon(TablerIcons.headphones));
    await tester.pump();
    expect(
      find.text(
        'Nothing here yet. Record a take, or add a track to play along with.',
      ),
      findsOneWidget,
    );
    await tester.tap(find.text('Add a track'));
    await tester.pump();
    expect(find.text('Choose from Files…'), findsOneWidget);
    await tester.tap(find.text('Gould 1981'));
    await tester.pump();
    await tester.tap(find.text('Add 1 track'));
    await tester.pump();
    expect(tools.track.name, 'Gould 1981');
    expect(find.text('Track · 1 of 1'), findsOneWidget);
  });
}
