import 'dart:io';

import 'package:encore_sheets/core/sample_data/sample_library.dart';
import 'package:encore_sheets/features/reader/display_modes.dart';
import 'package:encore_sheets/features/reader/practice/piano/piano_controller.dart';
import 'package:encore_sheets/features/reader/reader_gestures.dart';
import 'package:encore_sheets/features/reader/reader_models.dart';
import 'package:encore_sheets/features/reader/score_view/score_view.dart';
import 'package:encore_sheets/features/reader/settings/app_prefs.dart';
import 'package:encore_sheets/features/reader/settings/general_settings.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'reader_turns_helpers.dart';

/// Auto-scroll beside turns and drags in Scroll view: it waits for them,
/// then goes on.
void main() {
  late Score a;
  late Score b;

  setUp(() {
    Library.shared = Library.sample();
    [a, b, ...] = sampleScores;
    // A PDF of its own: the samples share one.
    Library.bumpRevision(b.id);
    ReaderPrefs.shared.gestures[ReaderGesture.hold] = ReaderAction.autoscroll;
  });
  tearDown(() => ReaderPrefs.shared.gestures.remove(ReaderGesture.hold));

  ScrollPosition list(WidgetTester tester) => tester
      .stateList<ScrollableState>(
        find.descendant(
          of: find.byType(ScoreView),
          matching: find.byType(Scrollable),
        ),
      )
      .firstWhere((s) => s.position.axis == Axis.vertical)
      .position;

  Future<void> frames(WidgetTester tester, int count) async {
    for (var i = 0; i < count; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
  }

  /// Auto-scroll on, a screen every 18 seconds.
  Future<void> start(
    WidgetTester tester,
    List<Score> scores, {
    ScrollMove move = ScrollMove.smooth,
  }) async {
    await pumpReader(tester, scores, display: (o) => o.continuous = true);
    DisplayModes.live
      ..scrollMove = move
      ..scrollSeconds = 18;
    readerView(tester).onGesture!(ReaderGesture.hold);
    await frames(tester, 3);
  }

  /// It moves on, a little at a time.
  Future<void> glides(WidgetTester tester) async {
    final from = list(tester).pixels;
    await frames(tester, 60);
    expect(list(tester).pixels - from, inInclusiveRange(20, 80));
  }

  testWidgets('a turn goes its whole way, then it glides on', (tester) async {
    openPdf(a, FakePdf(12));
    await start(tester, [a]);
    await glides(tester);
    final from = list(tester).pixels;
    await tester.sendKeyEvent(LogicalKeyboardKey.pageDown);
    await frames(tester, 20);
    expect(list(tester).pixels - from, greaterThan(400));
    await glides(tester);
    await closeReader(tester);
  });

  testWidgets('a turn that jumps lands too', (tester) async {
    GeneralSettings.shared.reduceMotion = true;
    addTearDown(() => GeneralSettings.shared.reduceMotion = false);
    openPdf(a, FakePdf(12));
    await start(tester, [a]);
    final from = list(tester).pixels;
    await tester.sendKeyEvent(LogicalKeyboardKey.pageDown);
    await frames(tester, 5);
    expect(list(tester).pixels - from, greaterThan(400));
    await glides(tester);
    await closeReader(tester);
  });

  testWidgets('a drag and its fling move the pages, then it glides on', (
    tester,
  ) async {
    openPdf(a, FakePdf(12));
    await start(tester, [a]);
    final finger = await tester.startGesture(const Offset(600, 600));
    for (var i = 0; i < 10; i++) {
      await finger.moveBy(const Offset(0, -30));
      await frames(tester, 1);
    }
    final dragged = list(tester).pixels;
    expect(dragged, greaterThan(230));
    // Still under the finger.
    await frames(tester, 30);
    expect(list(tester).pixels, dragged);
    for (var i = 0; i < 4; i++) {
      await finger.moveBy(
        const Offset(0, -30),
        timeStamp: Duration(milliseconds: 1000 + 16 * i),
      );
      await frames(tester, 1);
    }
    await finger.up(timeStamp: const Duration(milliseconds: 1064));
    await frames(tester, 20);
    expect(list(tester).pixels, greaterThan(dragged + 200));
    await frames(tester, 200);
    await glides(tester);

    // The finger lost, not lifted.
    final lost = await tester.startGesture(const Offset(600, 600));
    for (var i = 0; i < 5; i++) {
      await lost.moveBy(const Offset(0, -20));
      await frames(tester, 1);
    }
    await lost.cancel();
    await frames(tester, 200);
    await glides(tester);
    await closeReader(tester);
  });

  testWidgets('turns and gliding run on into the next piece', (tester) async {
    openPdf(a, FakePdf(2));
    openPdf(b, FakePdf(6));
    await start(tester, [a, b]);
    final first = readerView(tester).document;
    for (var i = 0; i < 8; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.pageDown);
      await frames(tester, 20);
      if (readerView(tester).document != first) break;
    }
    expect(readerView(tester).document, isNot(first));
    await frames(tester, 10);
    await glides(tester);
    await closeReader(tester);
  });

  testWidgets('it still ends at the end after a turn there', (tester) async {
    openPdf(a, FakePdf(2));
    await start(tester, [a]);
    for (var i = 0; i < 8; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.pageDown);
      await frames(tester, 20);
    }
    expect(list(tester).pixels, greaterThan(500));
    expect(find.text('End of score'), findsOneWidget);
    expect(tester.binding.transientCallbackCount, 0);
    await closeReader(tester);
  });

  testWidgets('pages stay put while the app is hidden', (tester) async {
    void app(List<AppLifecycleState> states) =>
        states.forEach(tester.binding.handleAppLifecycleStateChanged);
    app([AppLifecycleState.resumed]);
    openPdf(a, FakePdf(12));
    await pumpReader(tester, [a]);
    DisplayModes.live.pageSeconds = 1;
    readerView(tester).onGesture!(ReaderGesture.hold);
    // Timed by real time, a fifth of a second at most a tick.
    Future<void> ticks(int count) async {
      for (var i = 0; i < count; i++) {
        sleep(const Duration(milliseconds: 210));
        await tester.pump(const Duration(milliseconds: 50));
      }
    }

    app([AppLifecycleState.inactive, AppLifecycleState.hidden]);
    await ticks(8);
    app([AppLifecycleState.inactive, AppLifecycleState.resumed]);
    // Turns that came due meanwhile would show now.
    await frames(tester, 30);
    expect(readerView(tester).page, 0);
    await ticks(8);
    expect(readerView(tester).page, greaterThan(0));
    await closeReader(tester);
  });

  testWidgets("the metronome's turns leave Reflow's scroll speed alone", (
    tester,
  ) async {
    openPdf(a, FakePdf(3));
    await pumpReader(
      tester,
      [a],
      display: (o) => o
        ..view = ViewMode.reflow
        ..reflowScroll = true,
    );
    final speed = DisplayModes.live.reflowSpeed;
    PianoController.shared.tuning!.metronome.onAutoTurn!();
    await tester.pump();
    expect(DisplayModes.live.reflowSpeed, speed);
    // A pedal still changes it.
    await tester.sendKeyEvent(LogicalKeyboardKey.pageDown);
    await tester.pump();
    expect(DisplayModes.live.reflowSpeed, speed + 1);
    await closeReader(tester);
  });

  testWidgets('in steps, a drag is left alone and its wait starts over', (
    tester,
  ) async {
    openPdf(a, FakePdf(12));
    await start(tester, [a], move: ScrollMove.quarter);
    DisplayModes.live.scrollSeconds = 5;
    // Its timer goes by real time, a fifth of a second at most a tick: a
    // quarter of a screen is due after seven.
    Future<void> ticks(int count) async {
      for (var i = 0; i < count; i++) {
        sleep(const Duration(milliseconds: 210));
        await tester.pump(const Duration(milliseconds: 50));
      }
    }

    final finger = await tester.startGesture(const Offset(600, 600));
    for (var i = 0; i < 10; i++) {
      await finger.moveBy(const Offset(0, -20));
      await tester.pump(const Duration(milliseconds: 1));
    }
    final dragged = list(tester).pixels;
    expect(dragged, greaterThan(100));
    await ticks(8);
    expect(list(tester).pixels, dragged);
    await finger.cancel();
    await ticks(3);
    expect(list(tester).pixels, dragged);
    await ticks(6);
    await frames(tester, 45);
    expect(list(tester).pixels, closeTo(dragged + 200, 1));
    await closeReader(tester);
  });
}
