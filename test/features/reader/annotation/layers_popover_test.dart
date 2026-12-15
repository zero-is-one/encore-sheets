import 'package:encore_sheets/core/library/library.dart';
import 'package:encore_sheets/features/reader/annotation/ink/ink_model.dart';
import 'package:encore_sheets/features/reader/annotation/layers/score_layers.dart';
import 'package:encore_sheets/features/reader/annotation/layers_popover.dart';
import 'package:flutter/services.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../../../helpers/localized_app.dart';

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);
  setUp(() {
    Library.shared = Library.sample();
    ScoreInk.clearCache();
    SharedLayers.reset();
  });
  tearDown(SharedLayers.reset);

  Future<ScoreInk> pump(
    WidgetTester tester, {
    Size size = const Size(900, 700),
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final ink = ScoreInk.of(3);
    await tester.pumpWidget(
      LocalizedApp(
        home: Scaffold(
          body: Align(
            alignment: Alignment.topLeft,
            child: SingleChildScrollView(
              child: LayersPopover(ink: ink, onClose: () {}),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return ink;
  }

  Finder grip(String name) =>
      find.byTooltip('Move “$name”: drag, or use the arrow keys');

  Future<void> focus(WidgetTester tester, String name) async {
    Focus.of(
      tester.element(
        find.descendant(
          of: grip(name),
          matching: find.byIcon(TablerIcons.grip_vertical),
        ),
      ),
    ).requestFocus();
    await tester.pump();
  }

  testWidgets('each plus adds to its group, ready to name', (tester) async {
    final ink = await pump(tester);
    expect(find.text('No layers just for this score yet.'), findsOneWidget);
    await tester.tap(find.byTooltip('Add a layer to this score'));
    await tester.pumpAndSettle();
    expect(find.text('No layers just for this score yet.'), findsNothing);
    await tester.enterText(find.byType(TextField), 'Anna');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(ink.ownLayers.single.name, 'Anna');
    expect(ink.activeLayer.name, 'Anna');

    // Tapping elsewhere keeps the name typed.
    await tester.tap(find.byTooltip('Add a layer to every score'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Cues');
    await tester.tap(find.byTooltip('Hide “Anna”'));
    await tester.pumpAndSettle();
    expect([for (final l in SharedLayers.all) l.name], ['Cues', 'Performance']);
    expect(ink.ownLayers.single.visible, isFalse);
  });

  testWidgets('the menu moves a layer over, and Undo brings it back', (
    tester,
  ) async {
    final ink = await pump(tester);
    ink.addOwnLayer(AnnotationLayer('Anna'));
    await pump(tester);
    await tester.tap(find.byTooltip('More').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Use in every score'));
    await tester.pumpAndSettle();
    expect([for (final l in SharedLayers.all) l.name], ['Anna', 'Performance']);
    expect(find.text('“Anna” is now in every score'), findsOneWidget);
    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(ink.ownLayers.single.name, 'Anna');
    expect(SharedLayers.all, hasLength(1));
  });

  testWidgets('arrow keys on the grip reorder, and cross groups', (
    tester,
  ) async {
    SharedLayers.all.add(AnnotationLayer('Cues'));
    final ink = await pump(tester);
    await focus(tester, 'Cues');
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
    await tester.pumpAndSettle();
    expect([for (final l in SharedLayers.all) l.name], ['Cues', 'Performance']);
    // The grip keeps the keys: again takes it into This score.
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
    await tester.pumpAndSettle();
    expect(ink.ownLayers.single.name, 'Cues');
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pumpAndSettle();
    expect(ink.ownLayers, isEmpty);
    expect(SharedLayers.all.first.name, 'Cues');
    await tester.pump(const Duration(seconds: 10));
  });

  testWidgets('dragging by the dots moves a layer to the other group', (
    tester,
  ) async {
    SharedLayers.all.add(AnnotationLayer('Cues'));
    final ink = await pump(tester);
    final from = tester.getCenter(grip('Cues'));
    final to = tester.getCenter(find.byTooltip('Add a layer to every score'));
    final g = await tester.startGesture(from);
    await tester.pump(const Duration(milliseconds: 20));
    for (var i = 1; i <= 10; i++) {
      await g.moveTo(Offset.lerp(from, to - const Offset(0, 40), i / 10)!);
      await tester.pump(const Duration(milliseconds: 30));
    }
    await g.up();
    await tester.pumpAndSettle();
    expect(ink.ownLayers.single.name, 'Cues');
    expect(SharedLayers.all.single.name, 'Performance');
    await tester.pump(const Duration(seconds: 10));
  });

  testWidgets('the last layer can’t be deleted; a long list scrolls', (
    tester,
  ) async {
    await pump(tester);
    await tester.tap(find.byTooltip('More'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    expect(SharedLayers.all, hasLength(1));

    for (var i = 0; i < 20; i++) {
      SharedLayers.addNew(AnnotationLayer('Layer $i'));
    }
    await pump(tester, size: const Size(800, 420));
    expect(tester.takeException(), isNull);
    expect(find.text('Import…').hitTestable(), findsOneWidget);
  });
}
