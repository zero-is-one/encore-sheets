import 'dart:io';

import 'package:encore_sheets/core/sample_data/sample_library.dart';
import 'package:encore_sheets/features/reader/display_modes.dart';
import 'package:encore_sheets/features/reader/marks/score_marks.dart';
import 'package:encore_sheets/features/reader/reader_gestures.dart';
import 'package:encore_sheets/features/reader/reader_models.dart';
import 'package:encore_sheets/features/reader/score_view/reflow_strip.dart';
import 'package:encore_sheets/features/reader/score_view/score_view.dart';
import 'package:encore_sheets/features/reader/settings/app_prefs.dart';
import 'package:encore_sheets/features/reader/settings/general_settings.dart';
import 'package:encore_sheets/features/reader/widgets/autoscroll_transport.dart';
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

  group('Reflow', () {
    ScrollPosition strip(WidgetTester tester) => tester
        .stateList<ScrollableState>(
          find.descendant(
            of: find.byType(ReflowStrip),
            matching: find.byType(Scrollable),
          ),
        )
        .firstWhere((s) => s.position.axis == Axis.horizontal)
        .position;

    Future<void> startReflow(WidgetTester tester, ScrollMove move) async {
      ScoreMarks.of(a.id).zones.addAll({
        for (var p = 0; p < 12; p++)
          p: const [Rect.fromLTRB(0, .1, 1, .3), Rect.fromLTRB(0, .5, 1, .7)],
      });
      openPdf(a, FakePdf(12));
      await pumpReader(tester, [a], display: (o) => o.view = ViewMode.reflow);
      DisplayModes.live
        ..scrollMove = move
        ..reflowSeconds = 5;
      readerView(tester).onGesture!(ReaderGesture.hold);
      await frames(tester, 3);
    }

    testWidgets('glides; a pedal moves the music on, then it glides on', (
      tester,
    ) async {
      await startReflow(tester, ScrollMove.smooth);
      final width = strip(tester).viewportDimension;
      var from = strip(tester).pixels;
      await frames(tester, 60);
      expect(strip(tester).pixels - from, closeTo(width / 5, width / 20));
      from = strip(tester).pixels;
      await tester.sendKeyEvent(LogicalKeyboardKey.pageDown);
      await frames(tester, 20);
      expect(strip(tester).pixels - from, greaterThan(width * .49));
      expect(DisplayModes.live.reflowSeconds, 5);
      from = strip(tester).pixels;
      await frames(tester, 60);
      expect(strip(tester).pixels, greaterThan(from + width / 10));
      await closeReader(tester);
    });

    testWidgets('moves in steps', (tester) async {
      await startReflow(tester, ScrollMove.quarter);
      final width = strip(tester).viewportDimension;
      expect(strip(tester).pixels, 0);
      for (var i = 0; i < 8; i++) {
        sleep(const Duration(milliseconds: 210));
        await tester.pump(const Duration(milliseconds: 50));
      }
      await frames(tester, 30);
      expect(strip(tester).pixels, closeTo(width / 4, 1));
      await closeReader(tester);
    });
  });

  testWidgets('Slower and Faster are saved at once', (tester) async {
    openPdf(a, FakePdf(12));
    await start(tester, [a]);
    final saved = <int>[];
    DisplayModes.relay = () => saved.add(DisplayModes.live.scrollSeconds);
    addTearDown(() => DisplayModes.relay = null);
    for (final label in ['Slower', 'Slower', 'Faster']) {
      await tester.tap(find.text(label));
      await frames(tester, 3);
    }
    expect(saved, [19, 20, 19]);
    await closeReader(tester);
  });

  testWidgets('a tap clears the controls, the next one pauses', (tester) async {
    openPdf(a, FakePdf(12));
    await start(tester, [a]);
    final toggle = readerView(tester).onToggleControls;
    if (!readerView(tester).controlsHidden!()) {
      toggle();
      await frames(tester, 3);
    }
    expect(readerView(tester).controlsHidden!(), isTrue);
    await glides(tester);
    toggle();
    await frames(tester, 3);
    expect(readerView(tester).controlsHidden!(), isFalse);
    expect(find.byType(AutoscrollTransport), findsOneWidget);
    final paused = list(tester).pixels;
    await frames(tester, 60);
    expect(list(tester).pixels, paused);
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
