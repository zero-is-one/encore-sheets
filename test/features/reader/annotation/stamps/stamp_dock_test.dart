import 'package:encore_sheets/core/widgets/encore_widgets.dart';
import 'package:encore_sheets/features/reader/annotation/annotation_session.dart';
import 'package:encore_sheets/features/reader/annotation/ink/ink_model.dart';
import 'package:encore_sheets/features/reader/annotation/stamps/stamp_dock_slot.dart';
import 'package:encore_sheets/features/reader/annotation/stamps/stamp_draft.dart';
import 'package:encore_sheets/features/reader/annotation/stamps/stamp_strip.dart';
import 'package:encore_sheets/features/reader/annotation/stamps/stamp_tabs.dart';
import 'package:encore_sheets/features/reader/annotation/stamps/stamps.dart';
import 'package:encore_sheets/features/reader/annotation/toolbar_panels.dart';
import 'package:encore_sheets/features/reader/annotation/toolbar_parts.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../helpers/localized_app.dart';

/// The reader's stamps layout: the strip under where the toolbar would
/// be, the panel beside the page, and the panel over the page's bottom.
Future<AnnotationSession> pumpStamps(
  WidgetTester tester, {
  Size size = const Size(1200, 900),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final s = AnnotationSession()..choose(AnnotationTool.stamps);
  await tester.pumpWidget(
    LocalizedApp(
      home: Scaffold(
        body: Stack(
          children: [
            Row(
              children: [
                Expanded(
                  child: Align(
                    alignment: Alignment.topCenter,
                    child: ToolbarPanels(session: s, page: 1),
                  ),
                ),
                StampDockSlot(session: s, beside: true),
              ],
            ),
            Positioned.fill(child: StampDockSlot(session: s, beside: false)),
          ],
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return s;
}

Finder _icon(IconData icon) =>
    find.byWidgetPredicate((w) => w is AppIcon && w.icon == icon);

void resetStamps() {
  StampPrefs.shared.fromJson(const {});
  CustomStamps.shared.fromJson(const {});
  stampPaletteTab = null;
  stampMaker.value = null;
}

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);
  setUp(resetStamps);

  testWidgets('the rail switches the stamps; tapping one picks it', (
    tester,
  ) async {
    final s = await pumpStamps(tester);
    expect(find.byTooltip('Recent'), findsNothing);
    expect(find.byTooltip('mf'), findsOneWidget);

    await tester.tap(find.byTooltip('Tempo'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('mf'), findsNothing);
    await tester.tap(find.byTooltip('rit.'));
    await tester.pumpAndSettle();
    expect(s.stamp, 'rit.');
    // The header shows the chosen stamp's name.
    expect(find.text('rit.'), findsWidgets);

    // Picking doesn't reorder anything; placing it makes it recent.
    StampPrefs.shared.used('rit.');
    await tester.pumpAndSettle();
    expect(find.byTooltip('Recent'), findsOneWidget);
  });

  testWidgets('in portrait the panel runs along the bottom with chips', (
    tester,
  ) async {
    await pumpStamps(tester, size: const Size(800, 1200));
    expect(find.text('Dynamics'), findsOneWidget);
    final panel = tester.getRect(find.byType(TextField));
    expect(panel.top, greaterThan(600));
    await tester.tap(find.text('Tempo'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('rit.'), findsOneWidget);
  });

  testWidgets('search lists matches, and offers to make a text stamp', (
    tester,
  ) async {
    final s = await pumpStamps(tester);
    await tester.enterText(find.byType(TextField), 'fermata');
    await tester.pumpAndSettle();
    expect(find.byTooltip('Fermata above'), findsOneWidget);
    expect(find.byTooltip('mf'), findsNothing);
    await tester.tap(find.byTooltip('Fermata above'));
    expect(s.stamp, 'smufl:fermataAbove');

    await tester.enterText(find.byType(TextField), 'Solo B');
    await tester.pumpAndSettle();
    expect(find.textContaining('No stamps match'), findsOneWidget);
    await tester.tap(find.text('Make “Solo B” a stamp'));
    await tester.pumpAndSettle();
    expect(stampMaker.value?.text, 'Solo B');
    await tester.tap(find.text('Box'));
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    final made = CustomStamps.shared.items.single;
    expect(made.name, 'Solo B');
    expect(made.items.single.text, 'text:serif,box:Solo B');
    expect(s.stamp, made.id);
    expect(StampPrefs.shared.isFavourite(made.id), isTrue);
    expect(stampMaker.value, isNull);
    // Back on Mine, with the new stamp.
    expect(find.byTooltip('Solo B'), findsOneWidget);
    expect(find.text('Mine'), findsOneWidget);
  });

  testWidgets('a drawn stamp is saved under its name', (tester) async {
    final s = await pumpStamps(tester);
    await tester.tap(find.byTooltip('New stamp').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Draw'));
    await tester.pumpAndSettle();
    await tester.drag(find.text('Draw your stamp here'), const Offset(60, 20));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Swoosh');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    final made = CustomStamps.shared.items.single;
    expect(made.name, 'Swoosh');
    expect(made.items.single.kind, InkKind.pen);
    expect(s.stamp, made.id);
  });

  testWidgets('Mine lists saved stamps; holding one deletes it', (
    tester,
  ) async {
    final s = await pumpStamps(tester);
    await tester.tap(find.byTooltip('Mine'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Save as stamp'), findsOneWidget);
    // Mine ends in a New stamp tile, as well as the rail's.
    expect(find.byTooltip('New stamp'), findsNWidgets(2));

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

    // The toast's Undo brings it back.
    expect(find.text('Stamp deleted'), findsOneWidget);
    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(CustomStamps.shared.items, [made]);
    expect(find.byTooltip('Bow'), findsOneWidget);
  });

  testWidgets('the header star favourites the chosen stamp', (tester) async {
    final s = await pumpStamps(tester);
    await tester.tap(find.byTooltip('mf'));
    await tester.pumpAndSettle();
    expect(s.stamp, 'smufl:dynamicMF');
    await tester.tap(find.byTooltip('Add to favorites'));
    await tester.pumpAndSettle();
    expect(StampPrefs.shared.favourites, ['smufl:dynamicMF']);
    await tester.tap(find.byTooltip('Favorites'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('mp'), findsNothing);
    await tester.tap(find.byTooltip('Remove from favorites'));
    await tester.pumpAndSettle();
    expect(StampPrefs.shared.favourites, isEmpty);
    expect(find.byTooltip('Favorites'), findsNothing);
  });

  testWidgets('size and opacity step with − and +; colour picks', (
    tester,
  ) async {
    await pumpStamps(tester);
    final prefs = StampPrefs.shared;
    // The rail's New stamp is the first +.
    await tester.tap(_icon(TablerIcons.plus).at(1));
    expect(prefs.size, StampPrefs.defaultSize + StampPrefs.sizeStep);
    await tester.tap(_icon(TablerIcons.minus).at(1));
    expect(prefs.opacity, closeTo(0.9, 1e-9));
    await tester.pumpAndSettle();
    expect(find.text('90%'), findsOneWidget);

    await tester.tap(find.byType(ColorDot).at(1));
    expect(prefs.color, stampColors[1]);
    await tester.tap(find.text('Pen'));
    expect(prefs.color, isNull);
  });

  testWidgets('the panel folds down to a strip and back', (tester) async {
    StampPrefs.shared
      ..toggleFavourite('icon:eyeglass')
      ..used('rit.');
    final s = await pumpStamps(tester);
    await tester.tap(find.byTooltip('Show fewer stamps'));
    await tester.pumpAndSettle();
    expect(StampPrefs.shared.compact, isTrue);
    expect(find.byType(TextField), findsNothing);
    // The picked stamp, then favourites, then recent ones.
    expect(find.byTooltip('Flat'), findsOneWidget);
    expect(find.byTooltip('Glasses'), findsOneWidget);
    await tester.tap(find.byTooltip('rit.'));
    expect(s.stamp, 'rit.');

    // The size button opens the size, opacity and colour rows.
    expect(find.text('Opacity'), findsNothing);
    await tester.tap(find.byTooltip('Size'));
    await tester.pumpAndSettle();
    expect(find.text('Opacity'), findsOneWidget);

    await tester.tap(find.byTooltip('Show all stamps'));
    await tester.pumpAndSettle();
    expect(StampPrefs.shared.compact, isFalse);
    expect(find.byType(TextField), findsOneWidget);
  });

  testWidgets("the strip's + opens the panel on the maker", (tester) async {
    StampPrefs.shared.setCompact(true);
    await pumpStamps(tester);
    await tester.tap(find.byTooltip('New stamp'));
    await tester.pumpAndSettle();
    expect(StampPrefs.shared.compact, isFalse);
    expect(find.text('Text on the stamp'), findsOneWidget);
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    expect(stampMaker.value, isNull);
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
