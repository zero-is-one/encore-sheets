import 'package:encore_sheets/core/library/library.dart';
import 'package:encore_sheets/features/reader/annotation/annotation_session.dart';
import 'package:encore_sheets/features/reader/annotation/ink/ink_canvas.dart';
import 'package:encore_sheets/features/reader/annotation/ink/ink_model.dart';
import 'package:encore_sheets/features/reader/annotation/ink/text_edit.dart';
import 'package:encore_sheets/features/reader/annotation/layers/layer_moves.dart';
import 'package:encore_sheets/features/reader/annotation/layers/layers_window.dart';
import 'package:encore_sheets/features/reader/annotation/layers/layers_window_prefs.dart';
import 'package:encore_sheets/features/reader/annotation/layers/score_layers.dart';
import 'package:encore_sheets/features/reader/annotation/layers_popover.dart';
import 'package:encore_sheets/features/reader/annotation/rail/more_menu.dart';
import 'package:encore_sheets/features/reader/annotation/rail/tool_settings.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../../../helpers/localized_app.dart';

/// A line across the page at [y], told apart by its [width].
InkItem _line(double y, double width, {int layer = 0}) => InkItem(
  kind: InkKind.pen,
  layer: layer,
  color: const Color(0xFF111111),
  width: width,
  points: [Offset(0.1, y), Offset(0.9, y)],
);

InkItem _note(String text) => InkItem(
  kind: InkKind.text,
  layer: 0,
  color: const Color(0xFF111111),
  width: 18,
  points: const [Offset(0.1, 0.1)],
  text: text,
);

void main() {
  late ScoreInk ink;
  late AnnotationSession s;

  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);
  setUp(() {
    Library.shared = Library.sample();
    ScoreInk.clearCache();
    SharedLayers.reset();
    ToolSettings.shared.fromJson(const {});
    ink = ScoreInk.of(6)..pages.clear();
    s = AnnotationSession()..ink = ink;
  });
  tearDown(() {
    s.dispose();
    SharedLayers.reset();
    ToolSettings.shared.fromJson(const {});
  });

  List<double> chosen() => [
    for (final n in s.inkSelection) ink.on(s.inkPage!)[n].width,
  ];

  for (final mode in EraseMode.values) {
    testWidgets('the stylus’s eraser end keeps the same ink chosen ($mode)', (
      tester,
    ) async {
      ToolSettings.shared.erase = mode;
      ink.setPage(0, [_line(0.2, 2), _line(0.5, 3), _line(0.8, 4)]);
      s.selectPlaced(0, {1});
      await tester.pumpWidget(
        LocalizedApp(
          home: Center(
            child: SizedBox(
              width: 400,
              height: 500,
              child: InkCanvas(session: s, ink: ink, page: 0),
            ),
          ),
        ),
      );
      final o = tester.getTopLeft(find.byType(InkCanvas));
      final pen = await tester.createGesture(
        kind: PointerDeviceKind.invertedStylus,
      );
      // A tap erases what it lands on; the others start before the line.
      final from = mode == EraseMode.tap ? 60.0 : 20.0;
      await pen.down(o + Offset(from, 98));
      for (var x = from + 5; x <= 390; x += 5) {
        await pen.moveTo(o + Offset(x, 102));
      }
      await pen.up();
      await tester.pump();
      expect([for (final i in ink.on(0)) i.width], [3, 4]);
      expect(chosen(), [3]);
      s.deleteInkSelection();
      expect([for (final i in ink.on(0)) i.width], [4]);
    });
  }

  test('undoing an erase that left as many lines keeps the ink chosen', () {
    final (a, b, c) = (_line(0.2, 2), _line(0.5, 3), _line(0.8, 4));
    ink.setPage(0, [a, b, c]);
    // One went, another was cut in two.
    ink.setPage(0, [_line(0.5, 3), _line(0.5, 3.5), c]);
    s.selectPlaced(0, {2});
    s.undo();
    expect(chosen(), [4]);
  });

  testWidgets('hiding a layer lets go of the ink chosen on it', (tester) async {
    final l = AnnotationLayer('Cues');
    ink
      ..addOwnLayer(l)
      ..setPage(0, [_line(0.2, 2), _line(0.5, 3, layer: l.id)]);
    s.selectPlaced(0, {0, 1});
    await tester.pumpWidget(
      LocalizedApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: LayersPopover(ink: ink, onClose: () {}),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Hide “Cues”'));
    await tester.pump();
    expect(chosen(), [2]);
  });

  testWidgets('hiding a layer in the Layers window does too', (tester) async {
    LayersWindowPrefs.shared.show(on: true);
    addTearDown(() => LayersWindowPrefs.shared.fromJson(const {}));
    final l = AnnotationLayer('Cues');
    ink
      ..addOwnLayer(l)
      ..setPage(0, [_line(0.2, 2), _line(0.5, 3, layer: l.id)]);
    s.selectPlaced(0, {0, 1});
    await tester.pumpWidget(
      LocalizedApp(
        home: Scaffold(
          body: LayersWindow(ink: ink, insets: EdgeInsets.zero),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Hide “Cues”'));
    await tester.pump();
    expect(chosen(), [2]);
    s.deleteInkSelection();
    expect([for (final i in ink.on(0)) i.width], [3]);
  });

  testWidgets('a new note whose layer was hidden meanwhile is not chosen', (
    tester,
  ) async {
    s.tool = AnnotationTool.text;
    for (final shown in [false, true]) {
      s.startText(TextEdit.create(ink, 0, _note('')));
      s.textEdit!.controller.text = 'rit.';
      SharedLayers.all.single.visible = shown;
      AnnotationSession.layersChanged();
      s.finishText();
      expect(s.inkSelection, shown ? {1} : isEmpty);
    }
    expect(ink.on(0), hasLength(2));
    await tester.pump();
  });

  testWidgets('hiding a layer every score has redraws the other pieces '
      'showing too', (tester) async {
    LayersWindowPrefs.shared.show(on: true);
    addTearDown(() => LayersWindowPrefs.shared.fromJson(const {}));
    var redrawn = 0;
    void redraw() => redrawn++;
    final beside = ScoreInk.of(4)..addListener(redraw);
    addTearDown(() => beside.removeListener(redraw));
    for (final list in [
      LayersWindow(ink: ink, insets: EdgeInsets.zero),
      SingleChildScrollView(
        child: LayersPopover(ink: ink, onClose: () {}),
      ),
    ]) {
      SharedLayers.all.single.visible = true;
      redrawn = 0;
      await tester.pumpWidget(LocalizedApp(home: Scaffold(body: list)));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Hide “Performance”'));
      await tester.pump();
      expect(redrawn, greaterThan(0));
    }
  });

  testWidgets('opening Layers ends the note being typed, so moving its layer '
      'keeps it', (tester) async {
    ink.setPage(0, [_note('old')]);
    s
      ..tool = AnnotationTool.text
      ..startText(TextEdit.open(ink, 0, ink.on(0).single));
    s.textEdit!.controller.text = 'new';
    s.openLayers();
    expect(s.textEdit, isNull);
    expect(s.layersOpen, isTrue);
    ink.placeLayer(SharedLayers.all.single, own: true, at: 0);
    s.finishText();
    expect(ink.on(0).single.text, 'new');
    expect(ink.showsLayer(ink.on(0).single.layer), isTrue);
    await tester.pump();
  });

  group('Clear page', () {
    Future<void> clear(WidgetTester tester) async {
      late BuildContext context;
      await tester.pumpWidget(
        LocalizedApp(
          home: Builder(
            builder: (c) {
              context = c;
              return const SizedBox.expand();
            },
          ),
        ),
      );
      clearInkPage(context, s, 1);
      await tester.pump();
    }

    testWidgets('clears the note being typed too', (tester) async {
      ink.setPage(0, [_note('old')]);
      s.startText(TextEdit.open(ink, 0, ink.on(0).single));
      await clear(tester);
      s.finishText();
      expect(ink.on(0), isEmpty);
      await tester.pump(const Duration(seconds: 8));
      await tester.pumpAndSettle();
    });

    testWidgets('its Undo brings the page back under what was drawn since', (
      tester,
    ) async {
      ink.setPage(0, [_line(0.2, 2)]);
      await clear(tester);
      ink.add(0, _line(0.5, 3));
      // A step rewritten by a layer change is still that step.
      ink.relabel({0: 0});
      await tester.tap(find.text('Undo'));
      await tester.pumpAndSettle();
      expect([for (final i in ink.on(0)) i.width], [2, 3]);
    });

    testWidgets('its Undo keeps the ink placed since chosen', (tester) async {
      ink.setPage(0, [_line(0.2, 2)]);
      await clear(tester);
      ink.add(0, _line(0.5, 3));
      s.selectPlaced(0, {0});
      await tester.tap(find.text('Undo'));
      await tester.pumpAndSettle();
      expect([for (final i in ink.on(0)) i.width], [2, 3]);
      expect(chosen(), [3]);
    });

    testWidgets('its Undo does nothing once the clearing was undone', (
      tester,
    ) async {
      ink.setPage(0, [_line(0.2, 2)]);
      await clear(tester);
      s.undo();
      await tester.tap(find.text('Undo'));
      await tester.pumpAndSettle();
      expect([for (final i in ink.on(0)) i.width], [2]);
    });
  });
}
