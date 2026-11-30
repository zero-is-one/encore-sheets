import 'package:encore_sheets/features/reader/widgets/reader_tools_menu.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

Future<void> _pump(
  WidgetTester tester, {
  VoidCallback? onAnnotate,
  VoidCallback? onInsights,
}) async {
  tester.view.physicalSize = const Size(1200, 1600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: Align(
          alignment: Alignment.centerRight,
          child: ReaderToolsMenu(
            onClose: () {},
            onAnnotate: onAnnotate ?? () {},
            onDisplay: () {},
            onSettings: () {},
            onSupport: () {},
            onInsights: onInsights ?? () {},
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  testWidgets('hero cards open their tools', (tester) async {
    var annotated = false;
    await _pump(tester, onAnnotate: () => annotated = true);
    await tester.tap(find.text('Annotate'));
    expect(annotated, isTrue);
  });

  testWidgets('More tools folds open and closed', (tester) async {
    await _pump(tester);
    expect(find.text('Crop'), findsOneWidget);
    expect(find.text('Piano'), findsNothing);
    await tester.tap(find.text('More tools'));
    await tester.pump();
    expect(find.text('Piano'), findsOneWidget);
    await tester.tap(find.text('Fewer tools'));
    await tester.pump();
    expect(find.text('Piano'), findsNothing);
  });

  testWidgets('search filters every tool, folded ones included', (
    tester,
  ) async {
    await _pump(tester);
    await tester.enterText(find.byType(TextField), 'pi');
    await tester.pump();
    expect(find.text('Piano'), findsOneWidget);
    expect(find.text('Crop'), findsNothing);
    expect(find.text('More tools'), findsNothing);

    await tester.enterText(find.byType(TextField), 'zzz');
    await tester.pump();
    expect(find.text('No tools match "zzz"'), findsOneWidget);
  });

  testWidgets('Insights opens from More tools', (tester) async {
    var opened = false;
    await _pump(tester, onInsights: () => opened = true);
    await tester.tap(find.text('More tools'));
    await tester.pump();
    expect(find.text('Dashboard'), findsNothing);
    await tester.tap(find.text('Insights'));
    expect(opened, isTrue);
  });
}
