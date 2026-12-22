import 'package:encore_sheets/core/widgets/encore_widgets.dart';
import 'package:encore_sheets/core/widgets/floating_card.dart';
import 'package:encore_sheets/features/reader/annotation/annotation_toolbar.dart';
import 'package:encore_sheets/features/reader/annotation/ink/ink_model.dart';
import 'package:encore_sheets/features/reader/annotation/layers/layers_window_prefs.dart';
import 'package:encore_sheets/features/reader/annotation/layers/score_layers.dart';
import 'package:encore_sheets/features/reader/annotation/rail/annotation_rail.dart';
import 'package:encore_sheets/features/reader/annotation/rail/rail_dock.dart';
import 'package:encore_sheets/features/reader/annotation/rail/rail_prefs.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../helpers/localized_app.dart';

void main() {
  final prefs = LayersWindowPrefs.shared;
  late ScoreInk ink;
  late AnnotationLayer teacher;
  late AnnotationLayer mine;

  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);
  setUp(() {
    prefs.fromJson(const {});
    RailPrefs.shared
      ..fromJson(const {})
      ..dock(RailEdge.right, 0.5);
    ScoreInk.clearCache();
    SharedLayers.reset();
    teacher = AnnotationLayer('Teacher');
    mine = AnnotationLayer('Fingering');
    SharedLayers.all.add(teacher);
    ink = ScoreInk.of(3)..addOwnLayer(mine);
    SharedLayers.chosen = mine.id;
  });
  tearDown(() {
    prefs.fromJson(const {});
    SharedLayers.reset();
    ScoreInk.clearCache();
  });

  Future<void> pump(
    WidgetTester tester, {
    Size size = const Size(1200, 900),
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      LocalizedApp(
        home: Scaffold(
          body: AnnotationToolbarLayer(
            page: 1,
            session: AnnotationSession()..ink = ink,
            onDone: () {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Rect card(WidgetTester tester) => tester.getRect(
    find
        .descendant(
          of: find.byType(FloatingCard),
          matching: find.byType(FrostedPanel),
        )
        .first,
  );

  testWidgets('More turns it on and off', (tester) async {
    await pump(tester);
    expect(find.byType(FloatingCard), findsNothing);
    await tester.tap(find.byTooltip('More'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Layers window'));
    await tester.pumpAndSettle();
    expect(find.byType(FloatingCard), findsOneWidget);
    expect(find.text('Layers window'), findsNothing);
    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();
    expect(prefs.open, isFalse);
    expect(find.byType(FloatingCard), findsNothing);
  });

  testWidgets('picks the layer drawn on, and hides one', (tester) async {
    prefs.show(on: true);
    await pump(tester);
    await tester.tap(find.text('Teacher'));
    await tester.pump();
    expect(ink.activeLayer, teacher);
    await tester.tap(find.byTooltip('Hide “Fingering”'));
    await tester.pump();
    expect(mine.visible, isFalse);
    expect(find.byTooltip('Show “Fingering”'), findsOneWidget);
  });

  testWidgets('folds to the name of the layer drawn on, and back', (
    tester,
  ) async {
    prefs.show(on: true);
    await pump(tester);
    await tester.tap(find.byTooltip('Fold to the name'));
    await tester.pumpAndSettle();
    expect(find.text('Fingering'), findsOneWidget);
    expect(find.text('Teacher'), findsNothing);
    // Kept with the preferences.
    final saved = prefs.toJson();
    prefs
      ..fromJson(const {})
      ..fromJson(saved);
    await tester.pumpAndSettle();
    expect(find.text('Teacher'), findsNothing);
    await tester.tap(find.text('Fingering'));
    await tester.pumpAndSettle();
    expect(find.text('Teacher'), findsOneWidget);
  });

  testWidgets('drags, and stays clear of the rail at any edge', (tester) async {
    prefs.show(on: true);
    await pump(tester);
    final before = card(tester);
    await tester.dragFrom(
      before.topLeft + const Offset(14, 20),
      const Offset(200, 150),
    );
    await tester.pumpAndSettle();
    expect(card(tester).left, greaterThan(before.left + 150));
    expect(card(tester).top, greaterThan(before.top + 100));
    for (final edge in RailEdge.values) {
      for (final folded in [false, true]) {
        prefs.fold(on: folded);
        RailPrefs.shared.dock(edge, 0.5);
        for (final at in const [
          Offset.zero,
          Offset(1, 0),
          Offset(0.5, 0.5),
          Offset(0, 1),
          Offset(1, 1),
          Offset(0.5, 0),
          Offset(0.5, 1),
        ]) {
          prefs.moveTo(at);
          await tester.pumpAndSettle();
          expect(
            card(tester).overlaps(tester.getRect(find.byType(AnnotationRail))),
            isFalse,
            reason: '$edge $at $folded',
          );
        }
      }
    }
  });

  testWidgets('many layers and long names fit a small window', (tester) async {
    for (var i = 0; i < 20; i++) {
      SharedLayers.all.add(
        AnnotationLayer('A layer with quite a long name, number $i'),
      );
    }
    prefs.show(on: true);
    await pump(tester, size: const Size(380, 420));
    expect(tester.takeException(), isNull);
    expect(card(tester).bottom, lessThanOrEqualTo(420));
    SharedLayers.chosen = SharedLayers.all.last.id;
    prefs.fold(on: true);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(card(tester).width, lessThanOrEqualTo(240));
  });
}
