import 'package:encore_sheets/core/widgets/encore_switch.dart';
import 'package:encore_sheets/features/reader/annotation/annotation_toolbar.dart';
import 'package:encore_sheets/features/reader/annotation/drawing_presets.dart';
import 'package:encore_sheets/features/reader/annotation/layers_popover.dart';
import 'package:encore_sheets/features/reader/annotation/rail/annotation_rail.dart';
import 'package:encore_sheets/features/reader/annotation/rail/eraser_glyph.dart';
import 'package:encore_sheets/features/reader/annotation/rail/option_controls.dart';
import 'package:encore_sheets/features/reader/annotation/rail/pen_strip.dart';
import 'package:encore_sheets/features/reader/annotation/rail/rail_prefs.dart';
import 'package:encore_sheets/features/reader/annotation/rail/tool_settings.dart';
import 'package:encore_sheets/features/reader/annotation/toolbar_parts.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../../../helpers/localized_app.dart';

Future<void> _pump(
  WidgetTester tester, {
  VoidCallback? onDone,
  AnnotationSession? session,
}) async {
  tester.view.physicalSize = const Size(1200, 900);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    LocalizedApp(
      home: Scaffold(
        body: AnnotationToolbarLayer(
          page: 3,
          session: session,
          onDone: onDone ?? () {},
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

double _railX(WidgetTester tester) =>
    tester.getCenter(find.byType(AnnotationRail)).dx;

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);
  setUp(() {
    RailPrefs.shared.fromJson(const {});
    ToolSettings.shared.fromJson(const {});
    AnnotationSession.presets
      ..clear()
      ..addAll(startingPresets());
  });

  testWidgets('the rail carries every tool; Ruler and Layers are in More', (
    tester,
  ) async {
    await _pump(tester);
    expect(find.byTooltip('Undo'), findsOneWidget);
    expect(find.byTooltip('Redo'), findsOneWidget);
    for (final name in ['Eraser', 'Stamps', 'Shapes', 'Text', 'Select']) {
      expect(find.byTooltip(name), findsOneWidget, reason: name);
    }
    expect(find.byTooltip('Ruler'), findsNothing);
    expect(find.byTooltip('Layers'), findsNothing);

    await tester.tap(find.byTooltip('More'));
    await tester.pumpAndSettle();
    expect(find.text('Shapes'), findsNothing);
    expect(find.text('Ruler'), findsOneWidget);
    expect(find.text('Layers'), findsOneWidget);
    expect(find.text('Customize toolbar'), findsOneWidget);
    expect(find.text('Discard changes'), findsNothing);
  });

  test('older saves gain Shapes and Select on the rail', () {
    RailPrefs.shared.fromJson(const {
      'tools': ['pencil', 'text'],
    });
    expect(RailPrefs.shared.tools, [
      AnnotationTool.pencil,
      AnnotationTool.shapes,
      AnnotationTool.text,
      AnnotationTool.select,
    ]);
    RailPrefs.shared.fromJson(const {
      'tools': ['pencil', 'text'],
      'extras': ['layers'],
    });
    expect(RailPrefs.shared.tools, [
      AnnotationTool.pencil,
      AnnotationTool.text,
    ]);
    expect(RailPrefs.shared.extras, [RailExtra.layers]);
  });

  testWidgets('tapping the pen in hand shows and hides its strip', (
    tester,
  ) async {
    await _pump(tester);
    // The starting pens, each on the rail.
    for (final name in ['Red pen', 'Highlighter', 'Blue pen']) {
      expect(find.byTooltip(name), findsOneWidget, reason: name);
    }
    expect(find.byTooltip('Edit pens'), findsNothing);

    await tester.tap(find.byTooltip('Black pen · tap again for options'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Edit pens'), findsOneWidget);

    await tester.tap(find.byTooltip('Black pen · tap again for options'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Edit pens'), findsNothing);

    // Another pen is picked up with one tap, its strip closed.
    await tester.tap(find.byTooltip('Highlighter'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Highlighter · tap again for options'), findsOne);
    expect(AnnotationSession.presets[AnnotationSession.penIndex].flat, isTrue);
    expect(find.byTooltip('Edit pens'), findsNothing);

    // A highlighter's strip offers highlighter sizes.
    await tester.tap(find.byTooltip('Highlighter · tap again for options'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Size 30'));
    await tester.pumpAndSettle();
    expect(AnnotationSession.presets[2].width, 30);
  });

  testWidgets('a pen’s strip opens level with that pen', (tester) async {
    await _pump(tester);
    for (final name in ['Black pen', 'Blue pen', 'Highlighter']) {
      if (find.byTooltip(name).evaluate().isNotEmpty) {
        await tester.tap(find.byTooltip(name));
        await tester.pumpAndSettle();
      }
      final pen = find.byTooltip('$name · tap again for options');
      await tester.tap(pen);
      await tester.pumpAndSettle();
      expect(
        tester.getCenter(find.byType(PenStrip)).dy,
        moreOrLessEquals(tester.getCenter(pen).dy, epsilon: 0.5),
        reason: name,
      );
      await tester.tap(pen);
      await tester.pumpAndSettle();
    }
  });

  testWidgets('Edit pens opens the pen manager over the reader', (
    tester,
  ) async {
    await _pump(tester);
    await tester.tap(find.byTooltip('Black pen · tap again for options'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Edit pens'));
    await tester.pumpAndSettle();
    expect(find.text('Stroke ends'), findsOneWidget);
    expect(find.byTooltip('Edit pens'), findsNothing);
    // Every saved pen is listed; picking one puts it in hand.
    expect(find.text('Blue pen'), findsOneWidget);
    await tester.tap(find.text('Blue pen'));
    await tester.pumpAndSettle();
    expect(AnnotationSession.penIndex, 3);

    // Duplicate adds a copy after it, in hand.
    await tester.tap(find.byTooltip('Duplicate pen'));
    await tester.pumpAndSettle();
    expect(AnnotationSession.presets, hasLength(5));
    expect(AnnotationSession.penIndex, 4);
    expect(AnnotationSession.presets[4].name, 'Blue pen copy');

    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    expect(find.text('Stroke ends'), findsNothing);

    // Escape closes it too.
    await tester.tap(find.byTooltip('Blue pen copy · tap again for options'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Edit pens'));
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.text('Stroke ends'), findsNothing);
  });

  test('moving a pen keeps the same pen in hand', () {
    final s = AnnotationSession();
    addTearDown(s.dispose);
    ToolSettings.shared.pen = 1;
    final red = AnnotationSession.presets[1];
    s.movePen(3, 0);
    expect(AnnotationSession.presets.first.name, 'Blue pen');
    expect(AnnotationSession.presets[AnnotationSession.penIndex], same(red));
    s.movePen(2, 3);
    expect(AnnotationSession.presets.last, same(red));
    expect(AnnotationSession.presets[AnnotationSession.penIndex], same(red));
  });

  testWidgets('+ adds a pen with the pen manager open; delete has undo', (
    tester,
  ) async {
    await _pump(tester);
    await tester.tap(find.byTooltip('New pen').first);
    await tester.pumpAndSettle();
    expect(AnnotationSession.presets, hasLength(5));
    expect(AnnotationSession.penIndex, 4);
    expect(find.text('Stroke ends'), findsOneWidget);
    expect(find.byTooltip('New pen · tap again for options'), findsOne);

    await tester.tap(find.byTooltip('Delete pen'));
    await tester.pumpAndSettle();
    expect(AnnotationSession.presets, hasLength(4));
    expect(find.text('Pen deleted'), findsOneWidget);
    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(AnnotationSession.presets, hasLength(5));
    expect(AnnotationSession.presets.last.name, 'New pen');
  });

  testWidgets('Customize toolbar moves tools and extras on and off the rail', (
    tester,
  ) async {
    await _pump(tester);
    await tester.tap(find.byTooltip('More'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Customize toolbar'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Shapes'));
    await tester.tap(find.text('Ruler'));
    await tester.tap(find.text('Layers'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    expect(RailPrefs.shared.shows(AnnotationTool.shapes), isFalse);
    expect(find.byTooltip('Shapes'), findsNothing);

    // Ruler turns on and off from the rail; Layers opens its popover.
    await tester.tap(find.byTooltip('Ruler'));
    await tester.pumpAndSettle();
    bool rulerLit() => tester
        .widget<ToolbarButton>(
          find.ancestor(
            of: find.byTooltip('Ruler'),
            matching: find.byType(ToolbarButton),
          ),
        )
        .selected;
    expect(rulerLit(), isTrue);
    await tester.tap(find.byTooltip('Ruler'));
    await tester.pumpAndSettle();
    expect(rulerLit(), isFalse);
    await tester.tap(find.byTooltip('Layers'));
    await tester.pumpAndSettle();
    expect(find.byType(LayersPopover), findsOneWidget);

    // More now offers Shapes, not Ruler or Layers.
    // The rail's More (the Layers popover's rows have one too).
    await tester.tap(
      find.descendant(
        of: find.byType(AnnotationRail),
        matching: find.byTooltip('More'),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Shapes'), findsOneWidget);
    expect(find.text('Ruler'), findsNothing);
    expect(find.text('Layers'), findsNothing);
  });

  testWidgets('the rail’s Eraser icon shows how it erases', (tester) async {
    await _pump(tester);
    EraseMode shown() => tester
        .widget<EraserGlyph>(
          find.descendant(
            of: find.byTooltip('Eraser'),
            matching: find.byType(EraserGlyph),
          ),
        )
        .mode;
    expect(shown(), EraseMode.drag);
    ToolSettings.shared.set(() => ToolSettings.shared.erase = EraseMode.box);
    await tester.pump();
    expect(shown(), EraseMode.box);
    ToolSettings.shared.set(() => ToolSettings.shared.erase = EraseMode.tap);
    await tester.pump();
    expect(shown(), EraseMode.tap);
  });

  testWidgets('the chip’s × finishes annotating', (tester) async {
    var done = false;
    await _pump(tester, onDone: () => done = true);
    expect(find.text('Annotating · p. 3 · Performance'), findsOneWidget);
    await tester.tap(find.byTooltip('Finish annotating'));
    expect(done, isTrue);
  });

  testWidgets('dragging the grip moves the rail anywhere; it stays put', (
    tester,
  ) async {
    await _pump(tester);
    final start = tester.getCenter(find.byType(AnnotationRail));
    expect(start.dx, greaterThan(1100));

    await tester.drag(find.byType(RailGrip), const Offset(-500, 60));
    await tester.pumpAndSettle();
    final moved = tester.getCenter(find.byType(AnnotationRail));
    expect(moved.dx, moreOrLessEquals(start.dx - 500, epsilon: 1));
    expect(moved.dy, moreOrLessEquals(start.dy + 60, epsilon: 1));

    // Dragged far off, it stops at the edge.
    await tester.drag(find.byType(RailGrip), const Offset(-2000, 0));
    await tester.pumpAndSettle();
    expect(RailPrefs.shared.at.dx, 0);
    expect(_railX(tester), lessThan(100));
  });

  testWidgets('double-tapping the grip snaps the rail to the nearest edge', (
    tester,
  ) async {
    await _pump(tester);
    // Just left of the middle, near the top of its room: the top is the
    // nearest edge.
    RailPrefs.shared.moveTo(const Offset(0.45, 0.05));
    await tester.pumpAndSettle();

    Future<void> doubleTap() async {
      final grip = find.byType(RailGrip);
      await tester.tap(grip);
      await tester.pump(const Duration(milliseconds: 50));
      await tester.tap(grip);
      await tester.pumpAndSettle();
    }

    await doubleTap();
    expect(RailPrefs.shared.at, const Offset(0.45, 0));

    // Now nearest the left edge.
    RailPrefs.shared.moveTo(const Offset(0.1, 0.5));
    await tester.pumpAndSettle();
    await doubleTap();
    expect(RailPrefs.shared.at, const Offset(0, 0.5));
    expect(_railX(tester), lessThan(100));
  });

  test('older saves keep their edge', () {
    RailPrefs.shared.fromJson(const {'right': false});
    expect(RailPrefs.shared.at, const Offset(0, 0.5));
    RailPrefs.shared.fromJson(const {'x': 0.3, 'y': 0.7});
    expect(RailPrefs.shared.at, const Offset(0.3, 0.7));
  });

  testWidgets('ending annotation closes the Layers popover', (tester) async {
    final session = AnnotationSession();
    addTearDown(session.dispose);
    tester.view.physicalSize = const Size(1200, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    Widget app({required bool annotating}) => LocalizedApp(
      home: Scaffold(
        body: annotating
            ? AnnotationToolbarLayer(page: 1, session: session, onDone: () {})
            : const SizedBox.shrink(),
      ),
    );

    await tester.pumpWidget(app(annotating: true));
    await tester.pumpAndSettle();
    // Opened without a rebuild: only the flag matters here.
    session.layersOpen = true;

    await tester.pumpWidget(app(annotating: false));
    expect(session.layersOpen, isFalse);

    await tester.pumpWidget(app(annotating: true));
    await tester.pumpAndSettle();
    expect(find.byType(LayersPopover), findsNothing);
  });

  testWidgets('each pen keeps its own stroke settings, one per line', (
    tester,
  ) async {
    await _pump(tester);
    await tester.tap(find.byTooltip('Black pen · tap again for options'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Edit pens'));
    await tester.pumpAndSettle();
    // Stroke ends, Draws and Smoothing as segments; Dashed and Pressure
    // as switches.
    for (final l in ['Stroke ends', 'Draws', 'Smoothing', 'Dashed']) {
      expect(find.text(l), findsOneWidget, reason: l);
    }
    expect(find.byType(OptionSegments), findsNWidgets(3));
    expect(find.byType(EncoreSwitch), findsNWidgets(2));

    final black = AnnotationSession.presets[0];
    final red = AnnotationSession.presets[1];
    expect(black.smoothing, Smoothing.low);
    await tester.tap(find.text('High'));
    await tester.pumpAndSettle();
    expect(black.smoothing, Smoothing.high);
    expect(red.smoothing, Smoothing.low, reason: 'other pens keep theirs');

    // Tapping the line or its switch flips the setting.
    await tester.tap(find.text('Dashed'));
    await tester.pumpAndSettle();
    expect(black.dashed, isTrue);
    await tester.tap(find.byType(EncoreSwitch).first);
    await tester.pumpAndSettle();
    expect(black.dashed, isFalse);
    await tester.tap(find.text('Pressure'));
    await tester.pumpAndSettle();
    expect(black.pressure, isFalse);
    expect(red.pressure, isTrue);

    // Dashed is only for freehand.
    await tester.tap(find.text('Line'));
    await tester.pumpAndSettle();
    expect(black.draws, PenDraws.line);
    expect(find.text('Dashed'), findsNothing);

    // Flat ends keep every line.
    await tester.tap(find.text('Flat'));
    await tester.pumpAndSettle();
    expect(black.flat, isTrue);
    expect(find.text('Smoothing'), findsOneWidget);
    expect(find.text('Draws'), findsOneWidget);
  });

  testWidgets('size and opacity step with − and +', (tester) async {
    await _pump(tester);
    await tester.tap(find.byTooltip('Black pen · tap again for options'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Edit pens'));
    await tester.pumpAndSettle();
    final black = AnnotationSession.presets[0];
    expect(black.width, 2);
    await tester.tap(find.byTooltip('More Size'));
    await tester.pumpAndSettle();
    expect(black.width, 2.5);
    await tester.tap(find.byTooltip('Less Size'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Less Size'));
    await tester.pumpAndSettle();
    expect(black.width, 1.5);
    await tester.tap(find.byTooltip('Less Opacity'));
    await tester.pumpAndSettle();
    expect(black.opacity, closeTo(0.95, 1e-9));
    await tester.tap(find.byTooltip('More Opacity'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('More Opacity'));
    await tester.pumpAndSettle();
    expect(black.opacity, 1, reason: 'kept in range');
  });
}
