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

  testWidgets('tapping or dragging the grip moves the rail across', (
    tester,
  ) async {
    await _pump(tester);
    expect(_railX(tester), greaterThan(600));

    await tester.tap(find.byType(RailGrip));
    await tester.pumpAndSettle();
    expect(_railX(tester), lessThan(600));
    expect(RailPrefs.shared.right, isFalse);

    // Dragged past the middle, it docks on the right again.
    await tester.drag(find.byType(RailGrip), const Offset(900, 0));
    await tester.pumpAndSettle();
    expect(_railX(tester), greaterThan(600));

    // A short drag sideways leaves it where it was, moved down.
    final y = tester.getCenter(find.byType(AnnotationRail)).dy;
    await tester.drag(find.byType(RailGrip), const Offset(-100, 80));
    await tester.pumpAndSettle();
    expect(_railX(tester), greaterThan(600));
    expect(tester.getCenter(find.byType(AnnotationRail)).dy, greaterThan(y));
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
