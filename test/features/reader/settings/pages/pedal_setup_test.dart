import 'package:encore_sheets/core/midi/midi_message.dart';
import 'package:encore_sheets/features/midi/midi_hub.dart';
import 'package:encore_sheets/features/reader/settings/app_prefs.dart';
import 'package:encore_sheets/features/reader/settings/double_press.dart';
import 'package:encore_sheets/features/reader/settings/pages/page_turners/press_box_controller.dart';
import 'package:encore_sheets/features/reader/settings/pages/page_turners_page.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../helpers/localized_app.dart';
import '../../../midi/fake_midi_backend.dart';

const _space = LogicalKeyboardKey.space;
const _enter = LogicalKeyboardKey.enter;

void main() {
  final bindings = InputBindings.shared;
  late FakeMidiBackend midi;
  late Duration now;

  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);
  setUp(() {
    bindings.restoreDefaults();
    now = const Duration(minutes: 1);
    final d = DoublePress.shared;
    final clock = d.clock;
    d.clock = () => now;
    addTearDown(() {
      d
        ..clock = clock
        ..milliseconds = 0;
      bindings.restoreDefaults();
      Restrictions.shared.passcode = null;
      Restrictions.shared.locked.clear();
    });
  });

  Future<void> open(WidgetTester tester, {Size? size}) async {
    midi = FakeMidiBackend();
    MidiHub.shared = MidiHub(() => midi);
    await tester.runAsync(MidiHub.shared.start);
    tester.view.physicalSize = size ?? const Size(600, 2600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      const LocalizedApp(
        home: Scaffold(body: SingleChildScrollView(child: PageTurnersPage())),
      ),
    );
    await tester.pump();
  }

  Future<void> press(
    WidgetTester tester,
    LogicalKeyboardKey key, {
    int after = 1000,
  }) async {
    now += Duration(milliseconds: after);
    await tester.sendKeyEvent(key);
    await tester.pump();
  }

  Future<void> pressMidi(WidgetTester tester, int controller) async {
    now += const Duration(seconds: 1);
    midi
      ..press([0xB0, controller, 127])
      ..press([0xB0, controller, 0]);
    await tester.pump();
  }

  Future<void> tap(WidgetTester tester, String text) async {
    await tester.tap(find.text(text).first);
    await tester.pump();
  }

  Future<void> start(WidgetTester tester) =>
      tap(tester, 'Set up left and right pedals');

  testWidgets('Space and Enter: left goes back, right goes on', (tester) async {
    await open(tester);
    await start(tester);
    expect(find.text('Press your left pedal'), findsOneWidget);
    await press(tester, _space);
    expect(find.text('Now press your right pedal'), findsOneWidget);
    // Nothing is saved yet.
    expect(bindings.actionFor(_space), ReaderAction.next);
    await press(tester, _enter);
    expect(find.text('Your pedals are set'), findsOneWidget);
    expect(bindings.actionFor(_space), ReaderAction.previous);
    expect(bindings.actionFor(_enter), ReaderAction.next);
    // The other modes still work.
    expect(bindings.actionFor(LogicalKeyboardKey.pageDown), ReaderAction.next);

    // Trying them turns the small page. A bounce of the last press doesn't.
    await press(tester, _enter, after: 80);
    expect(find.text('4'), findsOneWidget);
    await press(tester, _enter);
    expect(find.text('5'), findsOneWidget);
    await press(tester, _space);
    expect(find.text('4'), findsOneWidget);

    // A third pedal can be set there and then.
    await press(tester, LogicalKeyboardKey.f9);
    expect(find.text('Another pedal'), findsOneWidget);
    await tap(tester, 'Set');
    await tap(tester, 'Start / stop the metronome');
    expect(bindings.actionFor(LogicalKeyboardKey.f9), ReaderAction.metronome);

    await tap(tester, 'Undo');
    expect(bindings.actionFor(_space), ReaderAction.next);
    expect(bindings.actionFor(LogicalKeyboardKey.f9), isNull);
    expect(find.text('Press a pedal or key'), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('pedals that already work are left alone', (tester) async {
    await open(tester);
    await start(tester);
    await press(tester, LogicalKeyboardKey.arrowUp);
    await press(tester, LogicalKeyboardKey.arrowDown);
    expect(find.text('Your pedals already work'), findsOneWidget);
    expect(find.text('Undo'), findsNothing);
    await tap(tester, 'Done');
    expect(find.text('Press a pedal or key'), findsOneWidget);
  });

  testWidgets('the same key twice; one pedal turns on only', (tester) async {
    await open(tester);
    await start(tester);
    await press(tester, _space);
    // A bounce isn't the other pedal.
    await press(tester, _space, after: 100);
    expect(find.text('Now press your right pedal'), findsOneWidget);
    await press(tester, _space);
    expect(find.text('That was Space again'), findsOneWidget);
    await tap(tester, 'Use it for Next page only');
    expect(find.text('Not used'), findsOneWidget);
    expect(bindings.actionFor(_space), ReaderAction.next);
  });

  testWidgets('a key in use asks first; Escape changes nothing', (
    tester,
  ) async {
    await open(tester);
    await start(tester);
    await press(tester, LogicalKeyboardKey.home);
    expect(find.text('Home is already in use'), findsOneWidget);
    await tap(tester, 'Use for Previous page');
    expect(find.text('Now press your right pedal'), findsOneWidget);
    await press(tester, LogicalKeyboardKey.escape);
    expect(find.text('Press a pedal or key'), findsOneWidget);
    expect(find.text('Canceled. Nothing was changed.'), findsOneWidget);
    expect(bindings.actionFor(LogicalKeyboardKey.home), ReaderAction.pageTop);
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('after a quiet while it says what to check, still listening', (
    tester,
  ) async {
    await open(tester);
    await start(tester);
    expect(find.textContaining('Asleep?'), findsNothing);
    await tester.pump(PressBoxController.quietAfter);
    expect(find.textContaining('Asleep?'), findsOneWidget);
    await press(tester, _space);
    expect(find.textContaining('Asleep?'), findsNothing);
    expect(find.text('Now press your right pedal'), findsOneWidget);
    await tap(tester, 'Cancel');
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('MIDI shows in the box, can change, and can be set up', (
    tester,
  ) async {
    await open(tester);
    final hub = MidiHub.shared;
    final ran = <ReaderAction>[];
    hub.actions.listen(ran.add);
    // Bound with another value than the press will have.
    final pedal = MidiMessage.fromBytes([0xB0, 64, 90]);
    hub.bind(ReaderAction.next, pedal);
    await pressMidi(tester, 64);
    expect(find.text('CC 64 · ch 1'), findsOneWidget);
    expect(find.text('MIDI from FP-30X'), findsOneWidget);
    expect(ran, isEmpty);
    await tap(tester, 'Remove');
    expect(hub.actionFor(pedal), isNull);
    expect(find.text('Not set'), findsOneWidget);

    await start(tester);
    await pressMidi(tester, 64);
    await pressMidi(tester, 65);
    expect(hub.actionFor(pedal), ReaderAction.previous);
    await tap(tester, 'Undo');
    expect(hub.actionFor(pedal), isNull);

    // Bind… takes MIDI too.
    await tap(tester, 'Show / hide controls');
    await tap(tester, 'Bind…');
    await pressMidi(tester, 66);
    expect(
      hub.actionFor(MidiMessage.fromBytes([0xB0, 66, 1])),
      ReaderAction.controls,
    );
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('locked connections: MIDI shows, but stays as it is', (
    tester,
  ) async {
    await open(tester);
    MidiHub.shared.bind(
      ReaderAction.next,
      MidiMessage.fromBytes([0xB0, 64, 127]),
    );
    Restrictions.shared.update(() {
      Restrictions.shared.passcode = '1234';
      Restrictions.shared.locked.add(Restriction.connections);
    });
    await pressMidi(tester, 64);
    expect(find.textContaining('Locked by Restrictions.'), findsOneWidget);
    expect(find.text('Change'), findsNothing);
    expect(find.text('Remove'), findsNothing);
    await start(tester);
    await pressMidi(tester, 64);
    expect(
      find.textContaining('MIDI setup is locked by Restrictions'),
      findsOneWidget,
    );
    expect(find.text('Press your left pedal'), findsOneWidget);
  });

  testWidgets('a MIDI press that opens a score says so, and does not', (
    tester,
  ) async {
    await open(tester);
    final hub = MidiHub.shared;
    final opened = <int>[];
    hub.scoreRequests.listen(opened.add);
    hub.of(1).trigger = MidiMessage.fromBytes([0xB0, 20, 127]);
    await pressMidi(tester, 20);
    expect(find.textContaining('Opens '), findsOneWidget);
    expect(find.text('Set'), findsNothing);
    expect(opened, isEmpty);
    await start(tester);
    await pressMidi(tester, 20);
    expect(find.text('CC 20 · ch 1 is already in use'), findsOneWidget);
    expect(find.textContaining('Use for'), findsNothing);
  });

  testWidgets('a bounce is offered to be ignored, and then is', (tester) async {
    await open(tester);
    const down = LogicalKeyboardKey.arrowDown;
    await press(tester, down);
    await press(tester, down, after: 80);
    expect(find.textContaining('came twice, 0.08 s apart'), findsOneWidget);
    await tap(tester, 'Ignore double presses (0.2 s)');
    expect(DoublePress.shared.milliseconds, 200);
    expect(find.text('0.2 s'), findsOneWidget);
    await press(tester, down);
    await press(tester, down, after: 80);
    expect(find.textContaining('Second press ignored.'), findsOneWidget);
    // The row opens its times, the one in use checked.
    await tap(tester, 'Ignore double presses');
    await tester.pumpAndSettle();
    expect(find.text('0.5 s'), findsOneWidget);
    await tester.tap(find.text('0.3 s'));
    await tester.pumpAndSettle();
    expect(DoublePress.shared.milliseconds, 300);
    expect(find.text('0.3 s'), findsOneWidget);
  });

  testWidgets('fits a narrow window with large text, in every state', (
    tester,
  ) async {
    tester.platformDispatcher.textScaleFactorTestValue = 1.6;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await open(tester, size: const Size(320, 3200));
    await pressMidi(tester, 64);
    await start(tester);
    await tester.pump(PressBoxController.quietAfter);
    await pressMidi(tester, 64);
    await pressMidi(tester, 64);
    await pressMidi(tester, 65);
    expect(find.text('Your pedals are set'), findsOneWidget);
    await pressMidi(tester, 66);
    expect(tester.takeException(), isNull);
  });
}
