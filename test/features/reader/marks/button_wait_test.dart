import 'dart:convert';

import 'package:encore_sheets/core/midi/midi_message.dart';
import 'package:encore_sheets/features/reader/marks/action_buttons_editor.dart';
import 'package:encore_sheets/features/reader/marks/button_wait.dart';
import 'package:encore_sheets/features/reader/marks/mark_chip.dart';
import 'package:encore_sheets/features/reader/marks/page_marks_layer.dart';
import 'package:encore_sheets/features/reader/marks/score_marks.dart';
import 'package:encore_sheets/features/reader/marks/score_marks_json.dart';
import 'package:encore_sheets/features/reader/marks/wait_disc.dart';
import 'package:encore_sheets/features/reader/practice/practice_tools.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../helpers/localized_app.dart';

PageButton _button(
  ButtonAction action, {
  int wait = 2,
  WaitUnit unit = WaitUnit.seconds,
  String value = '',
  ButtonSize size = ButtonSize.medium,
  Offset at = const Offset(0.5, 0.5),
  List<MidiMessage>? midi,
}) => PageButton(
  page: 0,
  at: at,
  label: '',
  action: action,
  value: value,
  size: size,
  wait: wait,
  waitUnit: unit,
  midi: midi,
);

void main() {
  test('the wait is saved and copied; older buttons have none', () {
    final m = ScoreMarks.empty(1)
      ..buttons.add(_button(ButtonAction.audio, wait: 4, unit: WaitUnit.bars));
    final json = (jsonDecode(jsonEncode(marksToJson(m))) as Map)
        .cast<String, Object?>();
    for (final b in [
      marksFromJson(1, json).buttons.single,
      (ScoreMarks.empty(2)..copyFrom(m)).buttons.single,
    ]) {
      expect((b.wait, b.waitUnit), (4, WaitUnit.bars));
    }
    ((json['buttons']! as List).single as Map)
      ..remove('wait')
      ..remove('waitUnit');
    final old = marksFromJson(1, json).buttons.single;
    expect((old.wait, old.waits), (0, false));
  });

  test('a tempo button keeps its own beat', () {
    final m = Metronome()
      ..setMeter(6)
      ..setTempo(100, dotted: true);
    addTearDown(m.dispose);
    // Made before there was a choice: eighths.
    final old = _button(
      ButtonAction.tempo,
      wait: 1,
      unit: WaitUnit.bars,
      value: '180',
    );
    expect(buttonTempo(old, m), (bpm: 180, dotted: false));
    expect(waitLength(old, m).count, 6);
    old.dottedBeat = true;
    expect(waitLength(old, m).count, 2);
    final marks = ScoreMarks.empty(1)..buttons.add(old);
    final json = (jsonDecode(jsonEncode(marksToJson(marks))) as Map)
        .cast<String, Object?>();
    expect(marksFromJson(1, json).buttons.single.dottedBeat, isTrue);
    // Blank, it's the metronome's.
    expect(buttonTempo(_button(ButtonAction.tempo), m), (
      bpm: 100,
      dotted: true,
    ));
  });

  test('bars take the button’s tempo, else the metronome’s', () {
    final m = Metronome()
      ..setBpm(120)
      ..setMeter(3);
    addTearDown(m.dispose);
    WaitLength bars(ButtonAction a, [String value = '']) =>
        waitLength(_button(a, unit: WaitUnit.bars, value: value), m);
    expect(bars(ButtonAction.tempo, '60'), (
      count: 6,
      step: const Duration(seconds: 1),
    ));
    const half = Duration(milliseconds: 500);
    expect(bars(ButtonAction.tempo), (count: 6, step: half));
    // A start time isn't a tempo.
    expect(bars(ButtonAction.audioFrom, '60'), (count: 6, step: half));
    // Out of range, as the metronome takes it.
    expect(bars(ButtonAction.tempo, '1').step, const Duration(seconds: 2));
    expect(waitLength(_button(ButtonAction.tempo, value: '60'), m), (
      count: 2,
      step: const Duration(seconds: 1),
    ));
  });

  test('stopping never waits; starting does', () {
    final tools = PracticeTools();
    addTearDown(tools.dispose);
    bool stops(ButtonAction a, {bool scrolling = false}) =>
        buttonStops(_button(a), tools, scrolling: scrolling);
    expect(stops(ButtonAction.metronome), isFalse);
    tools.metronome.toggle();
    expect(stops(ButtonAction.metronome), isTrue);
    expect(stops(ButtonAction.tempo), isFalse);
    tools.metronome.toggle();
    expect(stops(ButtonAction.audio), isFalse);
    tools.track.play();
    expect(stops(ButtonAction.audio), isTrue);
    tools.track.pause();
    expect(stops(ButtonAction.autoscroll), isFalse);
    expect(stops(ButtonAction.autoscroll, scrolling: true), isTrue);
  });

  test('with no MIDI device it says so without waiting', () {
    final tools = PracticeTools();
    addTearDown(tools.dispose);
    final b = _button(
      ButtonAction.midi,
      midi: [const MidiMessage(MidiKind.programChange, value: 4)],
    );
    expect(buttonHasNothing(b, tools), isTrue);
    expect(buttonHasNothing(_button(ButtonAction.audio), tools), isFalse);
  });

  group('the countdown', () {
    late ButtonCountdown c;
    late List<PageButton> acted;
    setUp(() {
      c = ButtonCountdown();
      acted = [];
      addTearDown(c.dispose);
    });
    WaitTap tap(PageButton b, {bool atOnce = false}) => c.tap(
      b,
      atOnce: atOnce,
      length: (count: b.wait, step: const Duration(seconds: 1)),
      onDone: () => acted.add(b),
    );

    testWidgets('counts down, then acts once', (tester) async {
      final b = _button(ButtonAction.metronome);
      expect(tap(b), WaitTap.wait);
      expect((c.button, c.left), (b, 2));
      await tester.pump(const Duration(seconds: 1));
      expect(c.left, 1);
      expect(acted, isEmpty);
      await tester.pump(const Duration(seconds: 1));
      expect(c.button, isNull);
      expect(acted, [b]);
      await tester.pump(const Duration(seconds: 5));
      expect(acted, [b]);
    });

    testWidgets('a second tap cancels', (tester) async {
      final b = _button(ButtonAction.audio);
      tap(b);
      await tester.pump(const Duration(seconds: 1));
      expect(tap(b), WaitTap.cancel);
      await tester.pump(const Duration(seconds: 5));
      expect(c.button, isNull);
      expect(acted, isEmpty);
    });

    testWidgets('another waiting button replaces it', (tester) async {
      final b = _button(ButtonAction.pitch);
      tap(_button(ButtonAction.audio));
      await tester.pump(const Duration(seconds: 1));
      expect(tap(b), WaitTap.wait);
      await tester.pump(const Duration(seconds: 1));
      expect(acted, isEmpty);
      await tester.pump(const Duration(seconds: 1));
      expect(acted, [b]);
    });

    testWidgets('acting at once calls off only a wait for the same thing', (
      tester,
    ) async {
      final track = _button(ButtonAction.audio);
      tap(track);
      expect(tap(_button(ButtonAction.page)), WaitTap.act);
      expect(tap(_button(ButtonAction.pitch, wait: 0)), WaitTap.act);
      expect(c.button, track);
      expect(tap(_button(ButtonAction.audioPause)), WaitTap.act);
      expect(c.button, isNull);
      tap(_button(ButtonAction.tempo));
      expect(tap(_button(ButtonAction.metronome), atOnce: true), WaitTap.act);
      expect(c.button, isNull);
      await tester.pump(const Duration(seconds: 5));
      expect(acted, isEmpty);
    });
  });

  group('on the page', () {
    Future<ButtonCountdown> show(
      WidgetTester tester,
      PageButton b, {
      bool still = false,
      ValueNotifier<Matrix4>? zoom,
    }) async {
      final c = ButtonCountdown();
      addTearDown(c.dispose);
      final m = ScoreMarks.empty(1)..buttons.add(b);
      await tester.pumpWidget(
        LocalizedApp(
          home: MediaQuery(
            data: MediaQueryData(disableAnimations: still),
            child: Center(
              child: SizedBox(
                width: 360,
                height: 500,
                child: PageMarksLayer(
                  marks: m,
                  page: 0,
                  halfPage: false,
                  waiting: c,
                  zoom: zoom,
                  onJump: (_) {},
                  onButton: (b) => c.tap(
                    b,
                    atOnce: false,
                    length: waitLength(b, Metronome()),
                    onDone: () {},
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      return c;
    }

    for (final size in ButtonSize.values) {
      testWidgets('a ${size.name} button counts, and a tap cancels', (
        tester,
      ) async {
        // In the corner, where the countdown is kept whole.
        final b = _button(
          ButtonAction.metronome,
          size: size,
          at: const Offset(0.02, 0.98),
        );
        final c = await show(tester, b);
        await tester.tapAt(
          tester.getRect(find.byType(MarkChip)).topRight + const Offset(-4, 4),
        );
        await tester.pump();
        expect(find.text('2'), findsOneWidget);
        expect(find.byType(MarkChip), findsNothing);
        final disc = tester.getRect(find.byType(WaitDisc));
        final page = tester.getRect(find.byType(PageMarksLayer));
        expect(disc.width, greaterThanOrEqualTo(52));
        expect(page.expandToInclude(disc), page);
        expect(tester.getSize(find.text('2')).height, greaterThan(20));
        await tester.pump(const Duration(seconds: 1));
        expect(find.text('1'), findsOneWidget);
        await tester.tap(find.byType(WaitDisc));
        await tester.pump();
        expect(c.button, isNull);
        expect(find.byType(MarkChip), findsOneWidget);
      });
    }

    testWidgets('keeps its size when the page is zoomed', (tester) async {
      final zoom = ValueNotifier(Matrix4.diagonal3Values(2, 2, 1));
      addTearDown(zoom.dispose);
      await show(tester, _button(ButtonAction.metronome), zoom: zoom);
      await tester.tap(find.byType(MarkChip));
      await tester.pump();
      // The page itself is drawn twice as big.
      expect(tester.getRect(find.byType(WaitDisc)).width, 30);
    });

    testWidgets('with animations off the ring moves by steps', (tester) async {
      await show(tester, _button(ButtonAction.metronome), still: true);
      await tester.tap(find.byType(MarkChip));
      await tester.pump();
      expect(find.byType(TweenAnimationBuilder<double>), findsNothing);
      expect(find.text('2'), findsOneWidget);
      expect(tester.hasRunningAnimations, isFalse);
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('1'), findsOneWidget);
    });
  });

  test('only actions that start something wait', () {
    expect(
      {
        for (final a in ButtonAction.values)
          if (a.canWait) a,
      },
      {
        ButtonAction.metronome,
        ButtonAction.tempo,
        ButtonAction.pitch,
        ButtonAction.audio,
        ButtonAction.audioResume,
        ButtonAction.audioFrom,
        ButtonAction.autoscroll,
        ButtonAction.midi,
      },
    );
  });

  test('undo brings the wait back', () {
    final b = _button(ButtonAction.audio);
    final m = ScoreMarks.empty(1)..buttons.add(b);
    final e = ActionButtonsEditor(m)..record();
    b.wait = 5;
    e.undo();
    expect(m.buttons.single.wait, 2);
  });
}
