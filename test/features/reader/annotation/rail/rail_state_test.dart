import 'package:encore_sheets/core/sample_data/sample_library.dart';
import 'package:encore_sheets/core/theme/encore_colors.dart';
import 'package:encore_sheets/core/widgets/encore_widgets.dart';
import 'package:encore_sheets/features/reader/annotation/annotation_toolbar.dart';
import 'package:encore_sheets/features/reader/annotation/drawing_presets.dart';
import 'package:encore_sheets/features/reader/annotation/ink/ink_model.dart';
import 'package:encore_sheets/features/reader/annotation/rail/more_menu.dart';
import 'package:encore_sheets/features/reader/annotation/rail/options_handle.dart';
import 'package:encore_sheets/features/reader/annotation/rail/rail_dock.dart';
import 'package:encore_sheets/features/reader/annotation/rail/rail_prefs.dart';
import 'package:encore_sheets/features/reader/annotation/rail/tool_settings.dart';
import 'package:encore_sheets/features/reader/annotation/stamps/stamp_paint.dart';
import 'package:encore_sheets/features/reader/annotation/stamps/stamps.dart';
import 'package:encore_sheets/features/reader/annotation/toolbar_parts.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../helpers/localized_app.dart';

const _line = InkItem(
  kind: InkKind.pen,
  layer: 0,
  color: Color(0xFF000000),
  width: 2,
  points: [Offset(0.2, 0.5), Offset(0.8, 0.5)],
);

Future<AnnotationSession> _pump(
  WidgetTester tester, {
  AnnotationSession? session,
}) async {
  final s = session ?? AnnotationSession();
  tester.view.physicalSize = const Size(1200, 900);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    LocalizedApp(
      home: Scaffold(
        body: AnnotationToolbarLayer(page: 1, session: s, onDone: () {}),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return s;
}

/// Whether the rail button named [tooltip] can be tapped.
bool _enabled(WidgetTester tester, String tooltip) =>
    tester
        .widget<ToolbarButton>(
          find.ancestor(
            of: find.byTooltip(tooltip),
            matching: find.byType(ToolbarButton),
          ),
        )
        .onTap !=
    null;

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);
  setUp(() {
    Library.shared = Library.sample();
    ScoreInk.clearCache();
    RailPrefs.shared.fromJson(const {});
    ToolSettings.shared.fromJson(const {});
    AnnotationSession.presets
      ..clear()
      ..addAll(startingPresets());
  });

  testWidgets(
    'the handle is level with the tool in hand until its options open',
    (tester) async {
      final s = await _pump(tester);
      final handle = find.byType(OptionsHandle);
      // The pen in hand: the rail is along the top, so it hangs below.
      final pen = find.byTooltip(
        '${AnnotationSession.presets[AnnotationSession.penIndex].name} · tap again for options',
      );
      expect(tester.getCenter(handle).dx, tester.getCenter(pen).dx);
      expect(tester.getRect(handle).top, tester.getRect(pen).bottom + 7);

      await tester.tap(find.byTooltip('Eraser'));
      await tester.pumpAndSettle();
      final eraser = find.byTooltip('Eraser · tap again for options');
      expect(tester.getCenter(handle).dx, tester.getCenter(eraser).dx);
      expect(find.byType(RailHighlight), findsOneWidget);

      await tester.tap(handle);
      await tester.pumpAndSettle();
      expect(s.optionsOpen, isTrue);
      expect(handle, findsNothing);

      await tester.tap(eraser);
      await tester.pumpAndSettle();
      expect(handle, findsOneWidget);
    },
  );

  testWidgets('the handle goes with its tool as a short rail scrolls', (
    tester,
  ) async {
    RailPrefs.shared.dock(RailEdge.left, 0.5);
    await _pump(tester);
    tester.view.physicalSize = const Size(1200, 300);
    await tester.pumpAndSettle();
    final handle = find.byType(OptionsHandle);
    final pen = find.byTooltip(
      '${AnnotationSession.presets[AnnotationSession.penIndex].name} · tap again for options',
    );
    expect(tester.getCenter(handle).dy, tester.getCenter(pen).dy);
    expect(tester.getRect(handle).left, tester.getRect(pen).right + 7);
    await tester.drag(pen, const Offset(0, -400));
    await tester.pumpAndSettle();
    expect(tester.getSize(handle), Size.zero);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the Stamps button shows the stamp in hand, of any kind', (
    tester,
  ) async {
    final s = await _pump(tester);
    StampGlyph glyph() => tester.widget(find.byType(StampGlyph));
    expect(glyph().id, s.stamp);
    final button = tester.getSize(find.byTooltip('Stamps'));

    final mine = CustomStamps.shared.add('Line', [_line]);
    for (final id in [
      for (final c in stampCategories) ...c.stamps.map((d) => d.id),
      mine.id,
    ]) {
      s.takeStamp(id);
      await tester.pump();
      expect(glyph().id, id);
      expect(glyph().color, EncoreColors.amber);
      final size = tester.getSize(find.byType(StampGlyph));
      expect(size.width, lessThanOrEqualTo(button.width), reason: id);
      expect(size.height, lessThanOrEqualTo(button.height), reason: id);
    }
    expect(tester.takeException(), isNull);

    // Deleted while in hand: a plain rubber stamp.
    CustomStamps.shared.remove(mine.id);
    await tester.pump();
    expect(
      find.descendant(
        of: find.byType(StampGlyph),
        matching: find.byType(AppIcon),
      ),
      findsOneWidget,
    );
  });

  testWidgets('undo and redo are gray until there is a step to take', (
    tester,
  ) async {
    final ink = ScoreInk.of(5);
    await _pump(tester, session: AnnotationSession()..ink = ink);
    expect(_enabled(tester, 'Undo'), isFalse);
    expect(_enabled(tester, 'Redo'), isFalse);

    ink.add(0, _line);
    await tester.pump();
    expect(_enabled(tester, 'Undo'), isTrue);
    expect(_enabled(tester, 'Redo'), isFalse);

    await tester.tap(find.byTooltip('Undo'));
    await tester.pump();
    expect(ink.on(0), isEmpty);
    expect(_enabled(tester, 'Undo'), isFalse);
    expect(_enabled(tester, 'Redo'), isTrue);
  });

  testWidgets('Clear page is gray on an empty page; clearing offers Undo', (
    tester,
  ) async {
    final ink = ScoreInk.of(6);
    final s = await _pump(tester, session: AnnotationSession()..ink = ink);
    await tester.tap(find.byTooltip('More'));
    await tester.pumpAndSettle();
    final row = find.ancestor(
      of: find.text('Clear page'),
      matching: find.byType(MenuRow),
    );
    expect(tester.widget<MenuRow>(row).onTap, isNull);

    ink.add(0, _line);
    await tester.pump();
    expect(tester.widget<MenuRow>(row).onTap, isNotNull);
    await tester.tap(find.text('Clear page'));
    await tester.pump();
    expect(ink.on(0), isEmpty);
    expect(s.moreOpen, isFalse);
    expect(find.text('Page cleared'), findsOneWidget);

    await tester.tap(find.text('Undo'));
    await tester.pump();
    expect(ink.on(0), hasLength(1));
    expect(find.text('Page cleared'), findsNothing);
  });
}
