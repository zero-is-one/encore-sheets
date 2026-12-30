import 'package:encore_sheets/features/reader/annotation/annotation_toolbar.dart';
import 'package:encore_sheets/features/reader/annotation/drawing_presets.dart';
import 'package:encore_sheets/features/reader/annotation/ink/ink_model.dart';
import 'package:encore_sheets/features/reader/annotation/rail/annotation_rail.dart';
import 'package:encore_sheets/features/reader/annotation/rail/options_handle.dart';
import 'package:encore_sheets/features/reader/annotation/rail/rail_dock.dart';
import 'package:encore_sheets/features/reader/annotation/rail/rail_prefs.dart';
import 'package:encore_sheets/features/reader/annotation/rail/tool_settings.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../helpers/localized_app.dart';

/// The flat rail on an upright phone: two rows, everything in sight.
void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);
  setUp(() {
    RailPrefs.shared.fromJson(const {});
    ToolSettings.shared.fromJson(const {});
    AnnotationSession.presets
      ..clear()
      ..addAll(startingPresets());
  });

  Future<AnnotationSession> pump(WidgetTester tester, Size size) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final session = AnnotationSession()..ink = ScoreInk.of(3);
    await tester.pumpWidget(
      LocalizedApp(
        home: Scaffold(
          body: AnnotationToolbarLayer(
            page: 3,
            session: session,
            onDone: () {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return session;
  }

  final all = [
    for (final n in [
      'Black pen · tap again for options',
      'Blue pen',
      'New pen',
      'Eraser',
      'Stamps',
      'Shapes',
      'Text',
      'Select',
      'Undo',
      'Redo',
      'More',
    ])
      find.byTooltip(n),
  ];

  for (final width in [320.0, 360.0, 430.0]) {
    testWidgets('$width wide, every control is on screen', (tester) async {
      await pump(tester, Size(width, 700));
      final rail = tester.getRect(find.byType(AnnotationRail));
      expect(rail.height, AnnotationRail.stackedHeight);
      for (final f in all) {
        final r = tester.getRect(f);
        expect(r.left, greaterThanOrEqualTo(rail.left), reason: '$f');
        expect(r.right, lessThanOrEqualTo(rail.right), reason: '$f');
        expect(f.hitTestable(), findsOneWidget);
      }
    });
  }

  testWidgets('the handle is under the tool in hand, in either row', (
    tester,
  ) async {
    await pump(tester, const Size(360, 700));
    final handle = find.byType(OptionsHandle);
    final pen = tester.getRect(all.first);
    expect(tester.getRect(handle).center.dx, closeTo(pen.center.dx, 1));
    expect(
      tester.getRect(handle).top,
      closeTo(pen.bottom + RailHighlight.reach, 2),
    );
    await tester.tap(handle);
    await tester.pumpAndSettle();
    expect(find.byTooltip('Edit pens'), findsOneWidget);
    // Its options open below both rows.
    expect(
      tester.getRect(find.byTooltip('Edit pens')).top,
      greaterThan(tester.getRect(find.byType(AnnotationRail)).bottom),
    );

    await tester.tap(all.first);
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Eraser'));
    await tester.pumpAndSettle();
    final eraser = tester.getRect(
      find.byTooltip('Eraser · tap again for options'),
    );
    expect(tester.getRect(handle).center.dx, closeTo(eraser.center.dx, 1));
    expect(
      tester.getRect(handle).top,
      closeTo(tester.getRect(find.byType(AnnotationRail)).bottom, 1),
    );
  });

  testWidgets('along the bottom too; upright and on tablets one row', (
    tester,
  ) async {
    await pump(tester, const Size(360, 700));
    RailPrefs.shared.dock(RailEdge.bottom, 0.5);
    await tester.pumpAndSettle();
    expect(find.byType(OptionsHandle).hitTestable(), findsOneWidget);
    RailPrefs.shared.dock(RailEdge.right, 0.5);
    await tester.pumpAndSettle();
    expect(
      tester.getSize(find.byType(AnnotationRail)).width,
      AnnotationRail.thickness,
    );
    RailPrefs.shared.dock(RailEdge.top, 0.5);
    tester.view.physicalSize = const Size(768, 1024);
    await tester.pumpAndSettle();
    expect(
      tester.getSize(find.byType(AnnotationRail)).height,
      AnnotationRail.thickness,
    );
  });
}
