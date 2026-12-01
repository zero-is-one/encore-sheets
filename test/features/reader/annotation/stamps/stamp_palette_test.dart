import 'package:encore_sheets/features/reader/annotation/annotation_session.dart';
import 'package:encore_sheets/features/reader/annotation/ink/ink_model.dart';
import 'package:encore_sheets/features/reader/annotation/stamps/stamp_palette.dart';
import 'package:encore_sheets/features/reader/annotation/stamps/stamp_strip.dart';
import 'package:encore_sheets/features/reader/annotation/stamps/stamp_tabs.dart';
import 'package:encore_sheets/features/reader/annotation/stamps/stamps.dart';
import 'package:encore_sheets/features/reader/annotation/toolbar_parts.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../helpers/localized_app.dart';

Future<AnnotationSession> _pump(WidgetTester tester) async {
  tester.view.physicalSize = const Size(1200, 900);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final s = AnnotationSession()..tool = AnnotationTool.stamps;
  await tester.pumpWidget(
    LocalizedApp(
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
  setUp(() {
    StampPrefs.shared.fromJson(const {});
    CustomStamps.shared.fromJson(const {});
    stampPaletteTab = null;
  });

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

    // Picking doesn't reorder anything; placing it makes it recent.
    expect(find.text('Recent'), findsNothing);
    StampPrefs.shared.used('rit.');
    await tester.pumpAndSettle();
    expect(find.text('Recent'), findsOneWidget);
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

  testWidgets('Mine lists saved stamps; holding one deletes it', (
    tester,
  ) async {
    final s = await _pump(tester);
    await tester.tap(find.text('Mine'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Save as stamp'), findsOneWidget);

    final made = CustomStamps.shared.add('Bow', const [
      InkItem(
        kind: InkKind.pen,
        layer: 0,
        color: Color(0xFF111111),
        width: 2,
        points: [Offset(0.1, 0.1), Offset(0.2, 0.15)],
      ),
    ]);
    await tester.pumpAndSettle();
    expect(find.textContaining('Save as stamp'), findsNothing);
    await tester.tap(find.byTooltip('Bow'));
    expect(s.stamp, made.id);

    await tester.longPress(find.byTooltip('Bow'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Bow'), findsNothing);
    expect(CustomStamps.shared.items, isEmpty);
  });

  testWidgets('holding a stamp stars it onto a Favourites tab', (tester) async {
    await _pump(tester);
    await tester.longPress(find.byTooltip('mf'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add to favorites'));
    await tester.pumpAndSettle();
    expect(StampPrefs.shared.favourites, ['smufl:dynamicMF']);
    expect(find.text('Favorites'), findsOneWidget);
    await tester.tap(find.text('Favorites'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('mf'), findsOneWidget);
    expect(find.byTooltip('mp'), findsNothing);

    await tester.longPress(find.byTooltip('mf'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Remove from favorites'));
    await tester.pumpAndSettle();
    expect(StampPrefs.shared.favourites, isEmpty);
    expect(find.text('Favorites'), findsNothing);
  });

  testWidgets('the colour row sets the stamps colour, or the pen', (
    tester,
  ) async {
    await _pump(tester);
    await tester.tap(find.byType(ColorDot).at(1));
    await tester.pumpAndSettle();
    expect(StampPrefs.shared.color, stampColors[1]);
    await tester.tap(find.text('Pen'));
    await tester.pumpAndSettle();
    expect(StampPrefs.shared.color, isNull);
  });

  testWidgets('the palette folds down to a strip and back', (tester) async {
    StampPrefs.shared
      ..toggleFavourite('icon:eyeglass')
      ..used('rit.');
    final s = await _pump(tester);
    await tester.tap(find.byTooltip('Show fewer stamps'));
    await tester.pumpAndSettle();
    expect(StampPrefs.shared.compact, isTrue);
    expect(find.byType(TextField), findsNothing);
    // The picked stamp, then favourites, then recent ones.
    expect(find.byTooltip('Flat'), findsOneWidget);
    expect(find.byTooltip('Glasses'), findsOneWidget);
    await tester.tap(find.byTooltip('rit.'));
    expect(s.stamp, 'rit.');

    await tester.tap(find.byTooltip('Show all stamps'));
    await tester.pumpAndSettle();
    expect(StampPrefs.shared.compact, isFalse);
    expect(find.byType(TextField), findsOneWidget);
  });

  test('the strip lists the picked stamp, favourites, then recent ones', () {
    final p = StampPrefs.shared
      ..toggleFavourite('smufl:coda')
      ..used('rit.')
      ..used('smufl:coda');
    expect(stripStamps('rit.', p), ['smufl:coda', 'rit.']);
    expect(stripStamps('box:A', p), ['box:A', 'smufl:coda', 'rit.']);
  });
}
