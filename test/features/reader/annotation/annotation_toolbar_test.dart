import 'package:encore_sheets/features/reader/annotation/annotation_toolbar.dart';
import 'package:encore_sheets/features/reader/annotation/layers_popover.dart';
import 'package:encore_sheets/features/reader/annotation/rail/annotation_rail.dart';
import 'package:encore_sheets/features/reader/annotation/rail/rail_prefs.dart';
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
  setUp(() => RailPrefs.shared.fromJson(const {}));

  testWidgets('the rail carries the simple tools; the rest are in More', (
    tester,
  ) async {
    await _pump(tester);
    expect(find.byTooltip('Undo'), findsOneWidget);
    expect(find.byTooltip('Redo'), findsOneWidget);
    expect(find.byTooltip('Stamps'), findsOneWidget);
    expect(find.byTooltip('Text'), findsOneWidget);
    expect(find.text('Shapes'), findsNothing);

    await tester.tap(find.byTooltip('More'));
    await tester.pumpAndSettle();
    expect(find.text('Shapes'), findsOneWidget);
    expect(find.text('Select'), findsOneWidget);
    expect(find.text('Customize toolbar'), findsOneWidget);
    expect(find.text('Discard changes'), findsNothing);
  });

  testWidgets('tapping the chosen tool shows and hides its options', (
    tester,
  ) async {
    await _pump(tester);
    expect(find.text('Saved pens · hold one to edit'), findsNothing);

    await tester.tap(find.byTooltip('Pencil · tap again for options'));
    await tester.pumpAndSettle();
    expect(find.text('Saved pens · hold one to edit'), findsOneWidget);

    await tester.tap(find.byTooltip('Pencil · tap again for options'));
    await tester.pumpAndSettle();
    expect(find.text('Saved pens · hold one to edit'), findsNothing);

    // Another tool is chosen with one tap, its options closed.
    await tester.tap(find.byTooltip('Highlighter'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Highlighter · tap again for options'), findsOne);
    expect(find.text('Saved pens · hold one to edit'), findsNothing);
  });

  testWidgets('Customize toolbar puts a tool on the rail', (tester) async {
    await _pump(tester);
    await tester.tap(find.byTooltip('More'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Customize toolbar'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Shapes'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    expect(RailPrefs.shared.shows(AnnotationTool.shapes), isTrue);
    expect(find.byTooltip('Shapes'), findsOneWidget);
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
}
