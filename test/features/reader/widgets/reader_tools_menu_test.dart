import 'package:encore_sheets/features/reader/widgets/reader_tools_menu.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

Future<void> _pump(
  WidgetTester tester, {
  VoidCallback? onAnnotate,
  VoidCallback? onLogbook,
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
            onLogbook: onLogbook ?? () {},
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

  testWidgets('every tool is listed under its group', (tester) async {
    await _pump(tester);
    for (final label in ['This score', 'Practice', 'Library']) {
      expect(find.text(label), findsOneWidget);
    }
    for (final tool in ['Crop', 'Cue', 'Logbook', 'Backup']) {
      expect(find.text(tool), findsOneWidget);
    }
    expect(find.text('Piano'), findsNothing);
    expect(find.text('Record'), findsNothing);
    expect(find.text('More tools'), findsNothing);
  });

  testWidgets('search filters every tool into one flat list', (tester) async {
    await _pump(tester);
    await tester.enterText(find.byType(TextField), 'cu');
    await tester.pump();
    expect(find.text('Cue'), findsOneWidget);
    expect(find.text('Crop'), findsNothing);
    expect(find.text('Practice'), findsNothing);

    await tester.enterText(find.byType(TextField), 'zzz');
    await tester.pump();
    expect(find.text('No tools match "zzz"'), findsOneWidget);
  });

  testWidgets('Logbook opens from the Practice group', (tester) async {
    var opened = false;
    await _pump(tester, onLogbook: () => opened = true);
    await tester.tap(find.text('Logbook'));
    expect(opened, isTrue);
  });
}
