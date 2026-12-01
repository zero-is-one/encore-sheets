import 'package:encore_sheets/features/reader/annotation/annotation_session.dart';
import 'package:encore_sheets/features/reader/annotation/stamps/stamp_palette.dart';
import 'package:encore_sheets/features/reader/annotation/stamps/stamps.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

Future<AnnotationSession> _pump(WidgetTester tester) async {
  tester.view.physicalSize = const Size(1200, 900);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final s = AnnotationSession()..tool = AnnotationTool.stamps;
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: Center(child: StampPalette(session: s)),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return s;
}

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);
  setUp(() => StampPrefs.shared.fromJson(const {}));

  testWidgets('tabs switch the stamps; tapping one picks it', (tester) async {
    final s = await _pump(tester);
    expect(find.text('Recent'), findsNothing);
    expect(find.byTooltip('mf'), findsOneWidget);

    await tester.tap(find.text('Tempo'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('mf'), findsNothing);
    await tester.tap(find.text('rit.'));
    await tester.pumpAndSettle();
    expect(s.stamp, 'rit.');

    // Now used, it shows on a Recent tab.
    expect(find.text('Recent'), findsOneWidget);
    expect(StampPrefs.shared.recent, ['rit.']);
  });

  testWidgets('search lists matches from every tab', (tester) async {
    final s = await _pump(tester);
    await tester.enterText(find.byType(TextField), 'fermata');
    await tester.pumpAndSettle();
    expect(find.byTooltip('Fermata above'), findsOneWidget);
    expect(find.byTooltip('mf'), findsNothing);
    await tester.tap(find.byTooltip('Fermata above'));
    expect(s.stamp, 'smufl:fermataAbove');

    await tester.enterText(find.byType(TextField), 'qqqq');
    await tester.pumpAndSettle();
    expect(find.textContaining('No stamps match'), findsOneWidget);
  });
}
