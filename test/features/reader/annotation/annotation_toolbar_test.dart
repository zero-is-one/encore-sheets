import 'package:encore_sheets/features/reader/annotation/annotation_toolbar.dart';
import 'package:encore_sheets/features/reader/annotation/layers_popover.dart';
import 'package:encore_sheets/features/reader/annotation/toolbar_parts.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../../../helpers/localized_app.dart';

Future<void> _pump(WidgetTester tester, {VoidCallback? onDone}) async {
  tester.view.physicalSize = const Size(1200, 900);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    LocalizedApp(
      home: Scaffold(
        body: AnnotationToolbarLayer(page: 3, onDone: onDone ?? () {}),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Offset _barTopLeft(WidgetTester tester) =>
    tester.getTopLeft(find.byType(AnnotationToolbar));

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  testWidgets('starts easy; More shows the extra row and Less hides it', (
    tester,
  ) async {
    await _pump(tester);
    expect(find.byTooltip('Undo'), findsOneWidget);
    expect(find.byTooltip('Redo'), findsOneWidget);
    expect(find.byTooltip('Stamps'), findsNothing);

    await tester.tap(find.text('More'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Stamps'), findsOneWidget);
    expect(find.text('Less'), findsOneWidget);

    await tester.tap(find.text('Less'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Stamps'), findsNothing);
  });

  testWidgets('Done leaves annotation mode', (tester) async {
    var done = false;
    await _pump(tester, onDone: () => done = true);
    await tester.tap(find.text('Done'));
    expect(done, isTrue);
  });

  testWidgets('dragging a handle moves the bar and keeps it on screen', (
    tester,
  ) async {
    await _pump(tester);
    final start = _barTopLeft(tester);

    await tester.drag(find.byType(ToolbarGrip).first, const Offset(-100, 200));
    await tester.pumpAndSettle();
    final moved = _barTopLeft(tester);
    expect(moved.dx, lessThan(start.dx));
    expect(moved.dy, greaterThan(start.dy));

    await tester.drag(
      find.byType(ToolbarGrip).first,
      const Offset(-5000, 5000),
    );
    await tester.pumpAndSettle();
    final size = tester.getSize(find.byType(AnnotationToolbar));
    final clamped = _barTopLeft(tester);
    expect(clamped.dx, 0);
    expect(clamped.dy, closeTo(900 - size.height, 0.5));

    // Still takes taps once moved away from where it started.
    await tester.tap(find.text('More'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Stamps'), findsOneWidget);
    await tester.tap(find.text('Less'));
    await tester.pumpAndSettle();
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
            ? AnnotationToolbarLayer(page: 0, session: session, onDone: () {})
            : const SizedBox.shrink(),
      ),
    );

    await tester.pumpWidget(app(annotating: true));
    await tester.pumpAndSettle();
    // Opened without a rebuild: the popover's pills overflow in the test
    // font, and only the flag matters here.
    session.layersOpen = true;

    await tester.pumpWidget(app(annotating: false));
    expect(session.layersOpen, isFalse);

    await tester.pumpWidget(app(annotating: true));
    await tester.pumpAndSettle();
    expect(find.byType(LayersPopover), findsNothing);
  });
}
