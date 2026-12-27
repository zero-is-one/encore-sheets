import 'dart:io';

import 'package:encore_sheets/core/sample_data/sample_library.dart';
import 'package:encore_sheets/features/ensemble/ensemble_session.dart';
import 'package:encore_sheets/features/logbook/logbook_screen.dart';
import 'package:encore_sheets/features/reader/display_modes.dart';
import 'package:encore_sheets/features/reader/marks/score_marks.dart';
import 'package:encore_sheets/features/reader/practice/practice_tools.dart';
import 'package:encore_sheets/features/reader/reader_gestures.dart';
import 'package:encore_sheets/features/reader/reader_models.dart';
import 'package:encore_sheets/features/reader/score_view/score_view.dart';
import 'package:encore_sheets/features/reader/settings/app_prefs.dart';
import 'package:encore_sheets/features/reader/settings/general_settings.dart';
import 'package:encore_sheets/features/reader/widgets/reader_popover_layer.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'reader_turns_helpers.dart';

/// What a turn by hand means to the audio's page turns, the auto-turn
/// countdown and the button pedal.
void main() {
  late Score a;

  setUp(() {
    Library.shared = Library.sample();
    a = sampleScores.first;
    ReaderPrefs.shared.gestures[ReaderGesture.hold] = ReaderAction.autoscroll;
  });
  tearDown(() => ReaderPrefs.shared.gestures.remove(ReaderGesture.hold));

  int page(WidgetTester tester) => readerView(tester).page;
  void scrolling(DisplayOptions o) => o
    ..twoUp = false
    ..continuous = true;

  Future<void> press(
    WidgetTester tester, [
    LogicalKeyboardKey key = LogicalKeyboardKey.pageDown,
  ]) async {
    await tester.sendKeyEvent(key);
    await settleReader(tester);
  }

  /// The score's track, playing with no turns learnt yet.
  AudioTrack play(WidgetTester tester) {
    final practice = tester
        .widget<ReaderPopoverLayer>(
          find.byType(ReaderPopoverLayer, skipOffstage: false),
        )
        .at
        .practice;
    practice.audio.tickSomething();
    return practice.track
      ..turnPages = true
      ..clearCues()
      ..play();
  }

  List<int> learnt(AudioTrack t) => [for (final c in t.cues) c.page];

  /// The auto-turn timer goes by real time, a fifth of a second at most a
  /// tick.
  Future<void> ticks(WidgetTester tester, int count) async {
    for (var i = 0; i < count; i++) {
      sleep(const Duration(milliseconds: 210));
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  testWidgets('a half turn on the same page teaches the audio nothing', (
    tester,
  ) async {
    openPdf(a, FakePdf(6));
    await pumpReader(
      tester,
      [a],
      display: (o) => o
        ..twoUp = false
        ..turnBy = TurnBy.half,
    );
    final track = play(tester);
    await press(tester);
    expect(readerView(tester).layout.half, isTrue);
    expect(learnt(track), isEmpty);
    await press(tester);
    expect(page(tester), 1);
    expect(learnt(track), [2]);
    track.pause();
    await closeReader(tester);
  });

  testWidgets('scrolling on teaches the audio; going to a page only that one', (
    tester,
  ) async {
    openPdf(a, FakePdf(12));
    await pumpReader(tester, [a], display: scrolling);
    final track = play(tester);
    for (var i = 0; i < 8 && page(tester) < 2; i++) {
      await press(tester);
    }
    expect(learnt(track), [2, 3]);
    // Back over the edge of a page: not where the music was.
    for (var i = 0; i < 8 && page(tester) > 0; i++) {
      await press(tester, LogicalKeyboardKey.pageUp);
    }
    expect(page(tester), 0);
    expect(learnt(track), [2, 3]);

    // By a finger.
    track.clearCues();
    for (var i = 0; i < 6 && page(tester) < 1; i++) {
      await tester.dragFrom(const Offset(600, 700), const Offset(0, -500));
      await settleReader(tester);
    }
    expect(learnt(track), contains(2));

    // A cue scrolls the list there itself: nothing on the way is learnt.
    Ensemble.shared.onCommand!(RemoteCommand.page, 0);
    await settleReader(tester);
    track
      ..clearCues()
      ..onCue!(2);
    // By itself it would learn that page too: the track is following.
    track.clearCues();
    await settleReader(tester);
    expect(page(tester), 1);
    expect(learnt(track), isEmpty);
    track.pause();
    await closeReader(tester);
  });

  testWidgets('the button pedal starts over on a page scrolled to', (
    tester,
  ) async {
    final keys = InputBindings.shared
      ..bind(ReaderAction.nextButton, LogicalKeyboardKey.keyB);
    addTearDown(
      () => keys.unbind(ReaderAction.nextButton, LogicalKeyboardKey.keyB),
    );
    PageButton button(int page, double y, int bpm) => PageButton(
      page: page,
      at: Offset(0.5, y),
      label: '$bpm',
      action: ButtonAction.tempo,
      value: '$bpm',
    );
    final buttons = ScoreMarks.of(a.id).buttons;
    final was = [...buttons];
    addTearDown(
      () => buttons
        ..clear()
        ..addAll(was),
    );
    buttons
      ..clear()
      ..addAll([button(0, 0.1, 61), button(1, 0.1, 62), button(1, 0.5, 63)]);
    openPdf(a, FakePdf(12));
    await pumpReader(tester, [a], display: scrolling);
    await press(tester, LogicalKeyboardKey.keyB);
    final metronome = tester
        .widget<ReaderPopoverLayer>(
          find.byType(ReaderPopoverLayer, skipOffstage: false),
        )
        .at
        .practice
        .metronome;
    expect(metronome.bpm, 61);
    for (var i = 0; i < 8 && page(tester) < 1; i++) {
      await press(tester);
    }
    await press(tester, LogicalKeyboardKey.keyB);
    expect(metronome.bpm, 62);
    await closeReader(tester);
  });

  Future<void> autoTurn(WidgetTester tester, {required FitMode fit}) async {
    openPdf(a, FakePdf(6));
    await pumpReader(
      tester,
      [a],
      display: (o) => o
        ..twoUp = false
        ..halfTurns = false
        ..fit = fit
        ..scrollStep = ScrollStep.screen,
    );
    DisplayModes.live.pageSeconds = 1;
    readerView(tester).onGesture!(ReaderGesture.hold);
    await tester.pump();
  }

  testWidgets('a step down a tall page by hand restarts its countdown', (
    tester,
  ) async {
    await autoTurn(tester, fit: FitMode.width);
    await ticks(tester, 4);
    await tester.sendKeyEvent(LogicalKeyboardKey.pageDown);
    await tester.pump();
    // At the bottom: a timed turn would leave the page.
    expect(
      tester.state<ScoreViewState>(find.byType(ScoreView)).moreOnPage,
      isFalse,
    );
    await ticks(tester, 3);
    expect(page(tester), 0);
    await ticks(tester, 3);
    await settleReader(tester);
    expect(page(tester), 1);
    await closeReader(tester);
  });

  testWidgets('auto-turn holds while another screen covers the score', (
    tester,
  ) async {
    await autoTurn(tester, fit: FitMode.page);
    LogbookScreen.open(tester.element(find.byType(ScoreView))).ignore();
    await settleReader(tester);
    await ticks(tester, 12);
    tester.state<NavigatorState>(find.byType(Navigator)).pop();
    await settleReader(tester);
    expect(page(tester), 0);
    await ticks(tester, 8);
    expect(page(tester), greaterThan(0));
    await closeReader(tester);
  });

  testWidgets('the button pedal leaves a button past the last page alone', (
    tester,
  ) async {
    final keys = InputBindings.shared
      ..bind(ReaderAction.nextButton, LogicalKeyboardKey.keyB);
    addTearDown(
      () => keys.unbind(ReaderAction.nextButton, LogicalKeyboardKey.keyB),
    );
    final buttons = ScoreMarks.of(a.id).buttons;
    final was = [...buttons];
    addTearDown(
      () => buttons
        ..clear()
        ..addAll(was),
    );
    buttons
      ..clear()
      ..add(
        PageButton(
          page: 3,
          at: const Offset(0.5, 0.5),
          label: 'x',
          action: ButtonAction.note,
          value: 'Breathe',
        ),
      );
    // The piece ends on its third page now, alone in its spread.
    openPdf(a, FakePdf(3));
    await pumpReader(
      tester,
      [a],
      display: (o) => o
        ..continuous = false
        ..halfTurns = false
        ..twoUp = true,
    );
    await press(tester);
    expect(page(tester), 2);
    await press(tester, LogicalKeyboardKey.keyB);
    expect(find.text('Breathe'), findsNothing);
    expect(find.text('No buttons on this page'), findsOneWidget);
    await closeReader(tester);
    await tester.pump(const Duration(seconds: 8));
  });
}
