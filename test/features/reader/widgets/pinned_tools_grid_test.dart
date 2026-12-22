import 'package:encore_sheets/features/face/face_turner.dart';
import 'package:encore_sheets/features/reader/widgets/reader_tools_menu.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../../../helpers/localized_app.dart';

Future<void> _pump(
  WidgetTester tester, {
  ValueChanged<ReaderTool>? onTool,
}) async {
  tester.view.physicalSize = const Size(1200, 1600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    LocalizedApp(
      home: Scaffold(
        body: Align(
          alignment: Alignment.centerRight,
          child: ReaderToolsMenu(
            onClose: () {},
            onTool: onTool ?? (_) {},
            onSettings: () {},
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

/// The pinned tile named [label] (its first match: the pins come first).
Finder _tile(String label) => find.text(label).first;

/// Holds [label]'s tile until it lifts ([hold]), then drags it to [to].
Future<TestGesture> _pickUp(
  WidgetTester tester,
  String label,
  Offset to, {
  Duration hold = const Duration(milliseconds: 400),
}) async {
  final g = await tester.startGesture(tester.getCenter(_tile(label)));
  await tester.pump(hold);
  // Small steps, so each target the pin passes over sees it.
  final from = tester.getCenter(_tile(label));
  for (var i = 1; i <= 8; i++) {
    await g.moveTo(Offset.lerp(from, to, i / 8)!);
    await tester.pump(const Duration(milliseconds: 16));
  }
  await tester.pumpAndSettle();
  return g;
}

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);
  setUp(
    () => pinnedTools.value = [
      ReaderTool.crop,
      ReaderTool.piano,
      ReaderTool.faceGestures,
      ReaderTool.logbook,
    ],
  );
  tearDown(() => pinnedTools.value = []);

  test('movedPin moves one tool and keeps the rest in order', () {
    const pins = [ReaderTool.crop, ReaderTool.piano, ReaderTool.faceGestures];
    expect(movedPin(pins, ReaderTool.crop, 2), [
      ReaderTool.piano,
      ReaderTool.faceGestures,
      ReaderTool.crop,
    ]);
    expect(movedPin(pins, ReaderTool.faceGestures, 0), [
      ReaderTool.faceGestures,
      ReaderTool.crop,
      ReaderTool.piano,
    ]);
    expect(
      movedPin(pins, ReaderTool.faceGestures, 9).last,
      ReaderTool.faceGestures,
    );
  });

  testWidgets('dragging a pin onto another takes its place', (tester) async {
    await _pump(tester);
    final g = await _pickUp(
      tester,
      'Crop',
      tester.getCenter(_tile('Face gestures')),
    );
    await g.up();
    await tester.pumpAndSettle();
    expect(pinnedTools.value, [
      ReaderTool.piano,
      ReaderTool.faceGestures,
      ReaderTool.crop,
      ReaderTool.logbook,
    ]);
  });

  testWidgets('a pin can move to another row', (tester) async {
    await _pump(tester);
    final g = await _pickUp(tester, 'Logbook', tester.getCenter(_tile('Crop')));
    await g.up();
    await tester.pumpAndSettle();
    expect(pinnedTools.value.first, ReaderTool.logbook);
  });

  testWidgets('the trash shows while dragging and unpins on drop', (
    tester,
  ) async {
    await _pump(tester);
    expect(find.text('Unpin'), findsNothing);
    final below = tester.getCenter(find.text('Library'));
    final g = await _pickUp(tester, 'Piano', below);
    expect(find.text('Unpin'), findsOneWidget);
    await g.up();
    await tester.pumpAndSettle();
    expect(pinnedTools.value, [
      ReaderTool.crop,
      ReaderTool.faceGestures,
      ReaderTool.logbook,
    ]);
    expect(find.text('Unpin'), findsNothing);
  });

  testWidgets('dropping a pin anywhere else puts it back', (tester) async {
    await _pump(tester);
    final before = [...pinnedTools.value];
    // Over Face gestures first (the order changes on screen), then up to the
    // title, away from the trash.
    final g = await _pickUp(
      tester,
      'Crop',
      tester.getCenter(_tile('Face gestures')),
    );
    await g.moveTo(tester.getCenter(find.text('Tools')));
    await tester.pumpAndSettle();
    await g.up();
    await tester.pumpAndSettle();
    expect(pinnedTools.value, before);
  });

  testWidgets('a tap on a pin still opens it', (tester) async {
    final opened = <ReaderTool>[];
    await _pump(tester, onTool: opened.add);
    await tester.tap(_tile('Face gestures'));
    expect(opened, [ReaderTool.faceGestures]);
    expect(pinnedTools.value.length, 4);
  });

  testWidgets('Alt+arrows move a focused pin', (tester) async {
    await _pump(tester);
    // Focus Piano's tile, then move it left and back right.
    Focus.of(tester.element(_tile('Piano'))).requestFocus();
    await tester.pump();
    await tester.sendKeyDownEvent(LogicalKeyboardKey.altLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.altLeft);
    await tester.pumpAndSettle();
    expect(pinnedTools.value.take(2), [ReaderTool.piano, ReaderTool.crop]);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.altLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.altLeft);
    await tester.pumpAndSettle();
    expect(pinnedTools.value.take(2), [ReaderTool.crop, ReaderTool.piano]);
  });

  testWidgets('pins not on this device keep their places', (tester) async {
    // Face gestures is only on phones and tablets.
    final face = FaceTurner.shared;
    FaceTurner.shared = FaceTurner(supported: false);
    addTearDown(() => FaceTurner.shared = face);
    pinnedTools.value = [
      ReaderTool.crop,
      ReaderTool.faceGestures,
      ReaderTool.piano,
      ReaderTool.logbook,
    ];
    await _pump(tester);
    final g = await _pickUp(tester, 'Logbook', tester.getCenter(_tile('Crop')));
    await g.up();
    await tester.pumpAndSettle();
    expect(pinnedTools.value, [
      ReaderTool.logbook,
      ReaderTool.faceGestures,
      ReaderTool.crop,
      ReaderTool.piano,
    ]);
    // One place on, past the one not shown.
    Focus.of(tester.element(_tile('Logbook'))).requestFocus();
    await tester.pump();
    await tester.sendKeyDownEvent(LogicalKeyboardKey.altLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.altLeft);
    await tester.pumpAndSettle();
    expect(pinnedTools.value, [
      ReaderTool.crop,
      ReaderTool.faceGestures,
      ReaderTool.logbook,
      ReaderTool.piano,
    ]);
  });

  testWidgets('editing pins: a pin drags at once and its tap opens nothing', (
    tester,
  ) async {
    final opened = <ReaderTool>[];
    await _pump(tester, onTool: opened.add);
    await tester.tap(find.byTooltip('Edit pins'));
    await tester.pumpAndSettle();
    await tester.tap(_tile('Crop'));
    expect(opened, isEmpty);
    // No hold: the drag starts as soon as the finger moves.
    final g = await _pickUp(
      tester,
      'Crop',
      tester.getCenter(_tile('Face gestures')),
      hold: const Duration(milliseconds: 16),
    );
    await g.up();
    await tester.pumpAndSettle();
    expect(pinnedTools.value.last, isNot(ReaderTool.crop));
    expect(pinnedTools.value.indexOf(ReaderTool.crop), 2);
  });
}
