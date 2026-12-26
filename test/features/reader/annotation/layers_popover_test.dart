import 'dart:convert';
import 'dart:io';

import 'package:encore_sheets/core/library/library.dart';
import 'package:encore_sheets/core/unsaved_work.dart';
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

  testWidgets('a name being typed is kept when the app closes', (tester) async {
    final ink = await pump(tester);
    await tester.tap(find.byTooltip('Add a layer to this score'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Anna');
    await UnsavedWork.saveAll();
    expect(ink.ownLayers.single.name, 'Anna');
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

  testWidgets('Import goes on ink that sync brought during the pick', (
    tester,
  ) async {
    const line = InkItem(
      kind: InkKind.pen,
      layer: 0,
      color: Color(0xFF000000),
      width: 2,
      points: [Offset(0.2, 0.5), Offset(0.8, 0.5)],
    );
    final dir = Directory.systemTemp.createTempSync('import_layer');
    addTearDown(() => dir.deleteSync(recursive: true));
    final file = File('${dir.path}/anna.encorelayer')
      ..writeAsStringSync(
        jsonEncode((ScoreInk.of(4)..add(0, line)).exportLayer(0, 'Anna')),
      );
    const channel = MethodChannel('plugins.flutter.io/file_selector');
    final messenger = tester.binding.defaultBinaryMessenger
      ..setMockMethodCallHandler(channel, (call) async {
        // On Android its own files have no type of theirs.
        final args = call.arguments as Map;
        final type = (args['acceptedTypeGroups'] as List).single;
        expect((type as Map)['mimeTypes'], [
          'application/json',
          'application/octet-stream',
        ]);
        // Meanwhile sync brings another device's ink.
        ScoreInk.forget(3);
        ScoreInk.of(3).add(1, line);
        return [file.path];
      });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));

    await pump(tester);
    await tester.runAsync(() async {
      await tester.tap(find.text('Import…'));
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await tester.pump();
    final now = ScoreInk.of(3);
    expect(now.ownLayers.single.name, 'Anna');
    expect(now.on(0), hasLength(1));
    expect(now.on(1), hasLength(1));
  });

  testWidgets('Import says so of a file that is no layer', (tester) async {
    final dir = Directory.systemTemp.createTempSync('import_layer');
    addTearDown(() => dir.deleteSync(recursive: true));
    final file = File('${dir.path}/other.json')..writeAsStringSync('{"a": 1}');
    const channel = MethodChannel('plugins.flutter.io/file_selector');
    final messenger = tester.binding.defaultBinaryMessenger
      ..setMockMethodCallHandler(channel, (_) async => [file.path]);
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));

    final ink = await pump(tester);
    await tester.runAsync(() async {
      await tester.tap(find.text('Import…'));
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await tester.pump();
    expect(ink.ownLayers, isEmpty);
    expect(find.text("That file isn't an Encore layer"), findsOneWidget);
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
