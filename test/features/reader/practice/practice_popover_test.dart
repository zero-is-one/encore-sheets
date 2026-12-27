import 'package:encore_sheets/core/unsaved_work.dart';
import 'package:encore_sheets/core/window_mode.dart';
import 'package:encore_sheets/features/reader/practice/audio_tool/audio_bar.dart';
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

  Future<PracticeTools> pumpAudio(WidgetTester tester) async {
    final tools = await pump(tester);
    await tester.tap(find.byIcon(TablerIcons.headphones));
    await tester.pump();
    return tools;
  }

  testWidgets(
    'Pitch is there on every system',
    (tester) async {
      final tools = await pumpAudio(tester);
      tools.track
        ..setPitch(2)
        ..setCents(5);
      await tester.pump();
      expect(find.text('Pitch'), findsOneWidget);
      await tester.tap(find.text('100%'));
      await tester.pump();
      expect(find.text('Semitones'), findsOneWidget);
      expect(find.text('Cents'), findsOneWidget);
      await tester.tap(find.text('Reset'));
      await tester.pump();
      expect((tools.track.pitch, tools.track.cents), (0, 0));
    },
    variant: const TargetPlatformVariant({
      TargetPlatform.android,
      TargetPlatform.iOS,
      TargetPlatform.macOS,
      TargetPlatform.windows,
    }),
  );

  testWidgets('the Audio tool plays what is ticked', (tester) async {
    final tools = await pumpAudio(tester);
    expect(find.text('AUDIO'), findsOneWidget);
    expect(find.text('Gould 1981'), findsOneWidget);
    expect(find.text('Record'), findsOneWidget);
    expect(find.text('Import audio'), findsOneWidget);

    // Space plays and pauses while the panel has focus.
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    expect(tools.trackPlaying, isTrue);
    await tester.pump(const Duration(seconds: 2));
    expect(tools.track.position, greaterThan(Duration.zero));
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    expect(tools.trackPlaying, isFalse);

    // A recording ticked plays along, or after it.
    await tester.tap(find.text('Recording 2'));
    await tester.pump();
    expect(tools.track.name, 'Gould 1981 + Recording 2');
    expect(find.byTooltip('On to the next audio'), findsNothing);
    await tester.tap(find.text('One after another'));
    await tester.pump();
    expect(find.text('1 of 2'), findsOneWidget);
    await tester.tap(find.byTooltip('On to the next audio'));
    await tester.pump();
    expect(find.text('2 of 2'), findsOneWidget);
    expect(tools.track.name, 'Recording 2');

    // Speed steps, and its value opens the rest.
    await tester.tap(find.byTooltip('Lower Speed'));
    await tester.pump();
    expect(tools.track.speed, closeTo(0.95, 1e-9));
    await tester.tap(find.text('95%'));
    await tester.pump();
    expect(find.text('Semitones'), findsOneWidget);
    await tester.tap(find.text('¾×'));
    await tester.pump();
    expect(tools.track.speed, 0.75);
  });

  testWidgets('with nothing ticked it says so', (tester) async {
    final tools = await pumpAudio(tester);
    await tester.tap(find.text('Gould 1981'));
    await tester.pump();
    expect(tools.track.linked, isFalse);
    expect(find.text('Tick what you want to hear.'), findsOneWidget);
  });

  testWidgets('the Loop page loops, and keeps loops', (tester) async {
    final tools = await pumpAudio(tester);
    final t = tools.track;
    await tester.tap(find.text('Loop').first);
    await tester.pump();
    // The next ten seconds, to begin with.
    expect((t.loopA, t.loopB), (Duration.zero, AudioTrack.newLoop));
    expect(find.text('0:10.0'), findsOneWidget);
    await tester.tap(find.byTooltip('Raise End'));
    await tester.tap(find.byTooltip('Raise Rest'));
    await tester.tap(find.byTooltip('Raise Faster by'));
    await tester.pump();
    expect(find.text('0:10.5'), findsOneWidget);
    expect((t.rest, t.ramp), (const Duration(seconds: 1), 0.05));

    await tester.tap(find.text('Save this loop'));
    await tester.pump();
    expect(find.text('Loop 1'), findsOneWidget);
    expect(find.text('Save this loop'), findsNothing);
    await tester.tap(find.text('Rename'));
    await tester.pump();
    await tester.enterText(find.byType(TextField), 'Coda');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    expect(find.text('Coda'), findsOneWidget);

    await tester.tap(find.text('Clear'));
    await tester.pump();
    expect(t.hasLoopPoints, isFalse);
    await tester.tap(find.text('Coda'));
    await tester.pump();
    expect((t.looping, t.playing), (true, true));
    expect(t.loopB, const Duration(milliseconds: 10500));
    await tester.tap(find.byTooltip('Delete Coda'));
    await tester.pump();
    expect(tools.audio.loops, isEmpty);
    t.pause();
  });

  testWidgets("a loop's name being typed is kept when the app closes", (
    tester,
  ) async {
    final tools = await pumpAudio(tester);
    await tester.tap(find.text('Loop').first);
    await tester.pump();
    await tester.tap(find.text('Save this loop'));
    await tester.pump();
    await tester.tap(find.text('Rename'));
    await tester.pump();
    await tester.enterText(find.byType(TextField), 'Coda');
    await UnsavedWork.saveAll();
    expect(tools.audio.loops.single.name, 'Coda');
  });

  testWidgets('dragging across the sound loops that part', (tester) async {
    final tools = await pumpAudio(tester);
    final t = tools.track;
    await tester.tap(find.text('Loop').first);
    await tester.pump();
    final bar = tester.getRect(find.byType(AudioBar));
    Offset at(double share) =>
        Offset(bar.left + 14 + (bar.width - 28) * share, bar.center.dy);
    final drag = await tester.startGesture(at(0.5));
    await drag.moveTo(at(0.6));
    await drag.moveTo(at(0.75));
    await drag.up();
    await tester.pump();
    final all = t.length.inMilliseconds;
    expect(t.loopA!.inMilliseconds, closeTo(all * 0.5, 500));
    expect(t.loopB!.inMilliseconds, closeTo(all * 0.75, 500));
    expect(t.looping, isTrue);

    // Its end drags on by itself.
    final end = await tester.startGesture(at(0.75) + const Offset(6, 0));
    await end.moveTo(at(0.85));
    await end.moveTo(at(0.9));
    await end.up();
    await tester.pump();
    expect(t.loopA!.inMilliseconds, closeTo(all * 0.5, 500));
    // Moved as far as the finger, from where it was.
    expect(t.loopB!.inMilliseconds, closeTo(all * 0.9 - 4200, 1000));
    // Heard from just before the end.
    expect(t.position, t.loopB! - const Duration(seconds: 2));

    // A tap plays from there.
    await tester.tapAt(at(0.6));
    await tester.pump();
    expect(t.position.inMilliseconds, closeTo(all * 0.6, 1000));
  });

  testWidgets('recording leaves the audio playing', (tester) async {
    final tools = await pumpAudio(tester);
    tools.toggleTrack();
    await tester.tap(find.text('Record'));
    await tester.pump();
    expect(tools.audio.recording, isNotNull);
    expect(tools.trackPlaying, isTrue);
    expect(find.text('0:00 · Stop'), findsOneWidget);
    await tester.tap(find.text('0:00 · Stop'));
    await tester.pump();
    expect(tools.audio.recording, isNull);
    expect(tools.trackPlaying, isTrue);
    expect(find.text('Recording 4'), findsOneWidget);
    tools.track.pause();
  });

  testWidgets('a score window only plays the audio', (tester) async {
    WindowMode.scoreWindow = true;
    addTearDown(() => WindowMode.scoreWindow = false);
    final tools = await pump(tester);
    await tester.tap(find.byIcon(TablerIcons.headphones));
    await tester.pump();
    expect(find.text('Record'), findsNothing);
    expect(find.text('Import audio'), findsNothing);
    expect(find.byIcon(TablerIcons.dots), findsNothing);
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    expect(tools.trackPlaying, isTrue);
    await tester.sendKeyEvent(LogicalKeyboardKey.space);

    // Loops kept can be played, but not changed or added to.
    await tester.tap(find.text('Loop').first);
    await tester.pump();
    expect(tools.track.hasLoopPoints, isTrue);
    expect(find.text('Save this loop'), findsNothing);
    tools.audio.keepLoop('Coda');
    tools.track.clearLoop();
    await tester.pump();
    expect(find.text('Rename'), findsNothing);
    expect(find.byTooltip('Delete Coda'), findsNothing);
    await tester.tap(find.text('Coda'));
    expect((tools.track.looping, tools.trackPlaying), (true, true));
    tools.track.pause();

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

  testWidgets('Tone shows the fifth only while it is on', (tester) async {
    final tools = await pump(tester);
    await tester.tap(find.byIcon(TablerIcons.wave_sine));
    await tester.pump();
    expect(find.text('A4'), findsOneWidget);
    expect(find.text('E5'), findsNothing);
    await tester.tap(find.text('Play the fifth too'));
    await tester.pump();
    expect(tools.toneFifth, isTrue);
    expect(find.text('E5'), findsOneWidget);
    expect(find.text('440.0 + 660.0 Hz'), findsOneWidget);
    await tester.tap(find.text('Play the fifth too'));
    await tester.pump();
    expect(find.text('E5'), findsNothing);
  });

  testWidgets('with nothing on the score, audio comes from the library', (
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
      find.text('Import audio to play along with, or record yourself.'),
      findsOneWidget,
    );
    await tester.tap(find.text('Import audio'));
    await tester.pump();
    expect(find.text('Choose from Files…'), findsOneWidget);
    await tester.tap(find.text('Gould 1981'));
    await tester.pump();
    expect(tools.track.name, 'Gould 1981');
  });

  testWidgets('Tone scrolls to its last setting in a small window', (
    tester,
  ) async {
    final tools = await pump(tester);
    tester.view.physicalSize = const Size(700, 420);
    await tester.tap(find.byIcon(TablerIcons.wave_sine));
    await tester.pump();
    final fifth = find.text('Play the fifth too');
    await tester.ensureVisible(fifth);
    await tester.pump();
    expect(tester.getRect(fifth).bottom, lessThan(420));
    await tester.tap(fifth);
    expect(tools.toneFifth, isTrue);
  });

  testWidgets('the audio fits a small window', (tester) async {
    await pumpAudio(tester);
    tester.view.physicalSize = const Size(700, 420);
    await tester.pump();
    expect(find.text('Record').hitTestable(), findsOneWidget);
    expect(tester.getRect(find.text('Record')).bottom, lessThan(420));
  });

  testWidgets('the metronome takes a time signature and a subdivision', (
    tester,
  ) async {
    final m = (await pump(tester)).metronome;
    await tester.tap(find.byTooltip('Triplets'));
    await tester.pump();
    expect(m.subdivision, 3);
    // Where the beat is an eighth, half of one is a sixteenth.
    await tester.tap(find.bySemanticsLabel('12/8'));
    await tester.pump();
    expect((m.beatsPerBar, m.subdivision), (12, 3));
    await tester.tap(find.byTooltip('Sixteenths'));
    expect(m.subdivision, 2);
  });

  testWidgets('6/8 lets a beat be a dotted quarter', (tester) async {
    final m = (await pump(tester)).metronome;
    expect(find.text('One beat is'), findsNothing);
    await tester.tap(find.bySemanticsLabel('6/8'));
    await tester.pump();
    expect(find.text('One beat is'), findsOneWidget);
    expect(find.bySemanticsLabel('Eighth = 120'), findsOneWidget);
    await tester.tap(find.byTooltip('Dotted quarter'));
    await tester.pump();
    expect((m.unit, m.bpm), (BeatUnit.dottedQuarter, 40));
    expect(find.bySemanticsLabel('Dotted quarter = 40'), findsOneWidget);
    expect(find.byTooltip('Triplets'), findsNothing);
    await tester.tap(find.byTooltip('Sixteenths'));
    expect(m.subdivision, 6);
    m.setBpm(120);
    await tester.tap(find.byTooltip('Eighth'));
    await tester.pump();
    expect(
      find.text('Eighths go up to 240, so this is slower than ♩. = 120.'),
      findsOneWidget,
    );
    // The time signatures in quarters show none of it.
    await tester.tap(find.bySemanticsLabel('4/4'));
    await tester.pump();
    expect(find.text('One beat is'), findsNothing);
    expect(find.text('240'), findsOneWidget);
  });

  testWidgets('the metronome scrolls in a short, narrow window', (
    tester,
  ) async {
    final m = (await pump(tester)).metronome;
    tester.view.physicalSize = const Size(360, 420);
    await tester.pump();
    await tester.ensureVisible(find.text('Autoturn'));
    await tester.pump();
    await tester.tap(find.text('Autoturn').hitTestable());
    expect(tester.getRect(find.text('Autoturn')).bottom, lessThan(420));
    await tester.ensureVisible(find.byTooltip('Sixteenths'));
    await tester.pump();
    await tester.tap(find.byTooltip('Sixteenths'));
    expect(m.subdivision, 4);
  });
}
