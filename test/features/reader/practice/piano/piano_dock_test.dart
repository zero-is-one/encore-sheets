import 'package:encore_sheets/core/widgets/encore_switch.dart';
import 'package:encore_sheets/features/reader/practice/piano/piano_controller.dart';
import 'package:encore_sheets/features/reader/practice/piano/piano_dock.dart';
import 'package:encore_sheets/features/reader/practice/piano/piano_keyboard.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../helpers/localized_app.dart';
import 'piano_controller_test.dart' show FakeVoices;

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  late FakeVoices voices;

  /// A 1000×800 window with the piano open on C4, 50px keys.
  Future<PianoController> pump(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1000, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    voices = FakeVoices();
    final piano = PianoController(voices: voices)
      ..keyWidth = 50
      ..first = 23
      ..height = 200
      ..show();
    addTearDown(piano.dispose);
    await tester.pumpWidget(
      LocalizedApp(
        home: Scaffold(
          body: Column(
            children: [
              const Expanded(child: SizedBox()),
              PianoDock(piano: piano, maxHeight: 600),
            ],
          ),
        ),
      ),
    );
    return piano;
  }

  /// A point on the keys: [x] across, [y] down from their top.
  Offset at(WidgetTester tester, double x, double y) =>
      tester.getTopLeft(find.byType(PianoKeyboard)) + Offset(x, y);

  testWidgets('docks a toolbar over the keys', (tester) async {
    await pump(tester);
    expect(tester.getSize(find.byType(PianoKeyboard)).height, 200);
    for (final icon in [
      TablerIcons.menu_2,
      TablerIcons.ripple,
      TablerIcons.settings,
      TablerIcons.x,
    ]) {
      expect(find.byIcon(icon), findsOneWidget);
    }
  });

  testWidgets('a slide across the keys plays each one', (tester) async {
    final piano = await pump(tester);
    final g = await tester.startGesture(at(tester, 10, 150));
    expect(piano.held, {60});
    await g.moveTo(at(tester, 60, 150));
    await g.moveTo(at(tester, 110, 150));
    expect(piano.held, {64});
    await g.up();
    expect(piano.held, isEmpty);
    expect(voices.log, [
      'play 60 @440',
      'stop 60',
      'play 62 @440',
      'stop 62',
      'play 64 @440',
      'stop 64',
    ]);
  });

  testWidgets('several fingers and the mouse play together', (tester) async {
    final piano = await pump(tester);
    final a = await tester.startGesture(at(tester, 10, 150));
    final b = await tester.startGesture(at(tester, 200, 40)); // F#4
    final mouse = await tester.startGesture(
      at(tester, 210, 150),
      kind: PointerDeviceKind.mouse,
    ); // G4
    await tester.pump();
    expect(piano.held, {60, 66, 67});
    await b.up();
    expect(piano.held, {60, 67});
    await a.up();
    await mouse.up();
    expect(piano.held, isEmpty);
  });

  testWidgets('two fingers slide at once, each playing its own keys', (
    tester,
  ) async {
    final piano = await pump(tester);
    final a = await tester.startGesture(at(tester, 10, 150)); // C4
    final b = await tester.startGesture(at(tester, 210, 150)); // G4
    await a.moveTo(at(tester, 60, 150)); // D4
    await b.moveTo(at(tester, 260, 150)); // A4
    expect(piano.held, {62, 69});
    await b.moveTo(at(tester, 310, 150)); // B4
    expect(piano.held, {62, 71});
    await a.up();
    await b.up();
    expect(piano.held, isEmpty);
    expect(voices.log.where((l) => l.startsWith('play')), [
      'play 60 @440',
      'play 67 @440',
      'play 62 @440',
      'play 69 @440',
      'play 71 @440',
    ]);
  });

  testWidgets('a slide back onto a key plays it again', (tester) async {
    await pump(tester);
    final g = await tester.startGesture(at(tester, 10, 150));
    await g.moveTo(at(tester, 60, 150));
    await g.moveTo(at(tester, 20, 150));
    await g.up();
    expect(voices.log.where((l) => l.startsWith('play')), [
      'play 60 @440',
      'play 62 @440',
      'play 60 @440',
    ]);
  });

  testWidgets('the keys in view get their sound ready first', (tester) async {
    final piano = await pump(tester);
    // 1000px of 50px keys from C4: C4 to B6, plus an octave either side.
    final first = voices.prepared.single;
    expect(first.take(36).toSet(), {for (var m = 60; m <= 95; m++) m});
    expect(first, containsAll([48, 107]));
    piano.setFirst(30);
    await tester.pump();
    expect(voices.prepared, hasLength(2));
  });

  testWidgets('the pedal button holds the pedal', (tester) async {
    final piano = await pump(tester);
    await tester.tap(find.byIcon(TablerIcons.ripple));
    expect(piano.pedal, isTrue);
    await tester.tapAt(at(tester, 10, 150));
    expect(voices.log, ['play 60 @440']);
  });

  testWidgets('dragging the toolbar resizes the keys', (tester) async {
    final piano = await pump(tester);
    await tester.drag(find.byIcon(TablerIcons.menu_2), const Offset(0, -60));
    await tester.pump();
    // Less the drag slop.
    expect(piano.height, greaterThanOrEqualTo(240));
    expect(tester.getSize(find.byType(PianoKeyboard)).height, piano.height);
  });

  testWidgets('the gear opens Labels, Zoom and tuning', (tester) async {
    final piano = await pump(tester);
    await tester.tap(find.byIcon(TablerIcons.settings));
    await tester.pump();
    expect(find.text('Labels'), findsOneWidget);
    expect(find.text('Zoom'), findsOneWidget);
    expect(find.text('Tuning A4 = 440 Hz'), findsOneWidget);

    await tester.tap(find.byIcon(TablerIcons.plus).first);
    expect(piano.keyWidth, 58);
    await tester.tap(find.byIcon(TablerIcons.plus).last);
    await tester.pump();
    expect(find.text('Tuning A4 = 441 Hz'), findsOneWidget);
    await tester.tap(find.byType(EncoreSwitch));
    expect(piano.labels, isFalse);

    // A tap outside closes it.
    await tester.tapAt(const Offset(10, 10));
    await tester.pump();
    expect(find.text('Zoom'), findsNothing);
  });

  testWidgets('a wheel past the last key turns back at once', (tester) async {
    final piano = await pump(tester);
    final mouse = TestPointer(9, PointerDeviceKind.mouse)
      ..hover(at(tester, 10, 150));
    Future<void> wheel(double by) async {
      await tester.sendEventToBinding(mouse.scroll(Offset(0, by)));
      await tester.pump();
    }

    for (var i = 0; i < 15; i++) {
      await wheel(100);
    }
    // 20 of the 52 white keys show.
    expect(piano.first, 32);
    await wheel(-100);
    expect(piano.first, 30);
  });

  testWidgets('X closes the piano', (tester) async {
    final piano = await pump(tester);
    await tester.tap(find.byIcon(TablerIcons.x));
    await tester.pump();
    expect(piano.open, isFalse);
    expect(find.byType(PianoKeyboard), findsNothing);
  });
}
