import 'package:encore_sheets/core/widgets/encore_widgets.dart';
import 'package:encore_sheets/features/reader/annotation/annotation_session.dart';
import 'package:encore_sheets/features/reader/annotation/color/color_picker.dart';
import 'package:encore_sheets/features/reader/annotation/drawing_presets.dart';
import 'package:encore_sheets/features/reader/annotation/ink/ink_model.dart';
import 'package:encore_sheets/features/reader/annotation/stamps/stamp_card.dart';
import 'package:encore_sheets/features/reader/annotation/stamps/stamp_draft.dart';
import 'package:encore_sheets/features/reader/annotation/stamps/stamp_maker.dart';
import 'package:encore_sheets/features/reader/annotation/stamps/stamp_on_page.dart';
import 'package:encore_sheets/features/reader/annotation/stamps/stamp_studio_pad.dart';
import 'package:encore_sheets/features/reader/annotation/stamps/stamp_tabs.dart';
import 'package:encore_sheets/features/reader/annotation/stamps/stamps.dart';
import 'package:encore_sheets/features/reader/annotation/toolbar_panels.dart';
import 'package:flutter/services.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../helpers/localized_app.dart';

/// The rail's panel with Stamps chosen (the stamps card), and the stamp
/// maker's layer over it.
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
            Center(
              child: SingleChildScrollView(
                child: ToolbarPanels(session: s, page: 1),
              ),
            ),
            Positioned.fill(child: StampStudioLayer(session: s)),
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

/// Picking a stamp closes the card, for placing it: opens it again.
Future<void> reopen(WidgetTester tester, AnnotationSession s) async {
  expect(s.optionsOpen, isFalse);
  s.update(() => s.optionsOpen = true);
  await tester.pumpAndSettle();
}

/// The tray's swatch of [color].
Finder _swatch(Color color) => find.byWidgetPredicate(
  (w) =>
      w is Container &&
      w.decoration is BoxDecoration &&
      (w.decoration! as BoxDecoration).color == color &&
      (w.decoration! as BoxDecoration).shape == BoxShape.circle,
);

void resetStamps() {
  StampPrefs.shared.fromJson(const {});
  CustomStamps.shared.fromJson(const {});
  stampPaletteTab = null;
  stampMaker.value = null;
}

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);
  setUp(resetStamps);

  testWidgets('choosing Stamps opens the card; a tap picks a stamp', (
    tester,
  ) async {
    final s = await pumpStamps(tester);
    expect(find.byType(StampCard), findsOneWidget);
    // One list: the categories follow one another.
    expect(find.text('DYNAMICS'), findsOneWidget);
    // Mine shows only once there are stamps of your own.
    expect(find.text('MINE'), findsNothing);
    expect(find.byTooltip('Recent'), findsNothing);

    await tester.tap(find.byTooltip('mf'));
    await tester.pump();
    expect(s.stamp, 'smufl:dynamicMF');
    await reopen(tester, s);

    // The index scrolls the list to a section.
    await tester.tap(find.byTooltip('Tempo'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('rit.'));
    expect(s.stamp, 'rit.');
    await reopen(tester, s);

    // Placing makes it recent: Recent heads the list.
    StampPrefs.shared.used('rit.');
    await tester.pumpAndSettle();
    expect(find.byTooltip('Recent'), findsOneWidget);
  });

  testWidgets('the sliders button opens the tray; its rows set the prefs', (
    tester,
  ) async {
    await pumpStamps(tester);
    final prefs = StampPrefs.shared;
    expect(find.text('Opacity'), findsNothing);
    await tester.tap(find.byTooltip('Size, opacity and colour'));
    await tester.pumpAndSettle();
    expect(prefs.trayOpen, isTrue);
    expect(find.text('Opacity'), findsOneWidget);

    // New stamp, beside the search, is the first +.
    await tester.tap(_icon(TablerIcons.plus).at(1));
    expect(prefs.size, StampPrefs.defaultSize + StampPrefs.sizeStep);
    await tester.tap(_icon(TablerIcons.minus).at(1));
    expect(prefs.opacity, closeTo(0.9, 1e-9));
    // The pen's swatches, the first lit.
    expect(prefs.color, StampPrefs.defaultColor);
    await tester.tap(_swatch(penColors[2]));
    expect(prefs.color, penColors[2]);

    // More colors opens the picker in a popup; the list stays.
    await tester.tap(find.byTooltip('More colors'));
    await tester.pumpAndSettle();
    expect(find.byType(ColorPicker), findsOneWidget);
    expect(find.text('DYNAMICS'), findsOneWidget);
    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();
    expect(find.byType(ColorPicker), findsNothing);
    expect(find.text('DYNAMICS'), findsOneWidget);

    // New stamp opens the maker on Draw.
    await tester.tap(find.byTooltip('New stamp'));
    await tester.pumpAndSettle();
    expect(stampMaker.value?.mode, MakerMode.draw);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(stampMaker.value, isNull);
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
    await reopen(tester, s);

    await tester.enterText(find.byType(TextField), 'Solo B');
    await tester.pumpAndSettle();
    expect(find.textContaining('No stamps match'), findsOneWidget);
    await tester.tap(find.text('Make “Solo B” a stamp'));
    await tester.pumpAndSettle();
    expect(stampMaker.value?.text, 'Solo B');
    expect(stampMaker.value?.mode, MakerMode.text);
    await tester.tap(find.byTooltip('Frame: Box'));
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    final made = CustomStamps.shared.items.single;
    expect(made.name, 'Solo B');
    expect(made.items.single.text, 'text:serif,box:Solo B');
    expect(s.stamp, made.id);
    expect(StampPrefs.shared.isFavourite(made.id), isTrue);
    expect(stampMaker.value, isNull);
    expect(find.byTooltip('Solo B'), findsWidgets);
  });

  testWidgets('the studio sheet draws, erases, undoes and saves', (
    tester,
  ) async {
    final s = await pumpStamps(tester);
    await tester.tap(find.byTooltip('New stamp'));
    await tester.pumpAndSettle();
    expect(find.text('Draw your stamp here'), findsOneWidget);
    expect(
      find.textContaining('ON THE PAGE', findRichText: true),
      findsOneWidget,
    );

    final pad = find.byType(StudioPad);
    await tester.drag(pad, const Offset(80, 20));
    await tester.pumpAndSettle();
    final d = stampMaker.value!;
    expect(d.strokes, hasLength(1));

    // The eraser rubs the line out; Undo brings it back.
    await tester.tap(find.byTooltip('Eraser'));
    await tester.pump();
    await tester.dragFrom(
      tester.getCenter(pad) + const Offset(40, 10),
      const Offset(4, 0),
    );
    await tester.pumpAndSettle();
    expect(d.strokes, isEmpty);
    await tester.tap(find.byTooltip('Undo'));
    await tester.pumpAndSettle();
    expect(d.strokes, hasLength(1));

    await tester.enterText(
      find.descendant(
        of: find.byType(StampStudio),
        matching: find.byType(TextField),
      ),
      'Swoosh',
    );
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    final made = CustomStamps.shared.items.single;
    expect(made.name, 'Swoosh');
    expect(made.items.single.kind, InkKind.pen);
    expect(s.stamp, made.id);
    expect(stampMaker.value, isNull);
  });

  testWidgets('Take photo says so when the camera is refused', (tester) async {
    const picker = MethodChannel('plugins.flutter.io/image_picker');
    final messenger = tester.binding.defaultBinaryMessenger;
    Object? answer = PlatformException(code: 'camera_access_denied');
    messenger.setMockMethodCallHandler(
      picker,
      (_) async => answer is PlatformException ? throw answer : answer,
    );
    addTearDown(() => messenger.setMockMethodCallHandler(picker, null));
    await pumpStamps(tester);
    await tester.tap(find.byTooltip('New stamp'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Picture'));
    await tester.pumpAndSettle();

    // Backing out of the camera says nothing.
    answer = null;
    await tester.tap(find.byTooltip('Take photo'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.textContaining('try again'), findsNothing);

    answer = PlatformException(code: 'camera_access_denied');
    await tester.tap(find.byTooltip('Take photo'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.textContaining('have permission for this'), findsOneWidget);

    answer = 'no_such_photo.jpg';
    await tester.runAsync(() async {
      await tester.tap(find.byTooltip('Take photo'));
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.textContaining('there any more'), findsOneWidget);
    expect(stampMaker.value!.source, isNull);
    await tester.pumpAndSettle(const Duration(seconds: 10));
  });

  testWidgets(
    'Mine shows once there are saved stamps; holding one deletes it',
    (tester) async {
      final s = await pumpStamps(tester);
      expect(find.text('MINE'), findsNothing);
      expect(find.byTooltip('New stamp'), findsOneWidget);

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
      expect(find.text('MINE'), findsOneWidget);
      await tester.tap(find.byTooltip('Bow'));
      expect(s.stamp, made.id);
      await reopen(tester, s);

      await tester.longPress(find.byTooltip('Bow'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete'));
      await tester.pumpAndSettle();
      expect(find.byTooltip('Bow'), findsNothing);
      expect(CustomStamps.shared.items, isEmpty);
      expect(find.text('MINE'), findsNothing);

      // The toast's Undo brings it back.
      expect(find.text('Stamp deleted'), findsOneWidget);
      await tester.tap(find.text('Undo'));
      await tester.pumpAndSettle();
      expect(CustomStamps.shared.items, [made]);
      expect(find.byTooltip('Bow'), findsOneWidget);
    },
  );

  testWidgets('the card fits a portrait tablet', (tester) async {
    await pumpStamps(tester, size: const Size(800, 1200));
    final card = tester.getRect(find.byType(StampCard));
    expect(card.width, stampCardWidth);
    expect(card.height, lessThan(1200));
    expect(tester.takeException(), isNull);
  });

  testWidgets('the studio sheet fits a small desktop window', (tester) async {
    await pumpStamps(tester, size: const Size(700, 560));
    openStampMaker();
    await tester.pumpAndSettle();
    expect(find.byType(StudioDrawTools), findsOneWidget);
    expect(find.byType(StampOnPage), findsOneWidget);
    for (final tab in ['Text', 'Picture']) {
      await tester.tap(
        find.descendant(of: find.byType(StampStudio), matching: find.text(tab)),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }
    expect(tester.takeException(), isNull);
  });
}
