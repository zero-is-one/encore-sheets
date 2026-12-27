import 'package:encore_sheets/core/sample_data/sample_library.dart';
import 'package:encore_sheets/core/widgets/color_parts.dart';
import 'package:encore_sheets/features/reader/annotation/annotation_session.dart';
import 'package:encore_sheets/features/reader/annotation/color/color_views.dart';
import 'package:encore_sheets/features/reader/annotation/ink/ink_model.dart';
import 'package:encore_sheets/features/reader/annotation/ink/text_edit.dart';
import 'package:encore_sheets/features/reader/annotation/rail/select_options.dart';
import 'package:encore_sheets/features/reader/annotation/rail/tool_settings.dart';
import 'package:encore_sheets/features/reader/annotation/stamps/stamp_actions.dart';
import 'package:encore_sheets/features/reader/annotation/stamps/stamps.dart';
import 'package:encore_sheets/features/reader/annotation/toolbar_parts.dart';
import 'package:encore_sheets/l10n/app_localizations_en.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../helpers/localized_app.dart';

InkItem _stroke(double x) => InkItem(
  kind: InkKind.pen,
  layer: 0,
  color: const Color(0xFF111111),
  width: 2,
  points: [Offset(x, 0.4), Offset(x + 0.05, 0.42)],
);

Future<AnnotationSession> _pump(
  WidgetTester tester, {
  bool stampActions = false,
}) async {
  final ink = ScoreInk.of(3)..setPage(0, [_stroke(0.2), _stroke(0.6)]);
  final session = AnnotationSession()
    ..tool = AnnotationTool.select
    ..ink = ink;
  await tester.pumpWidget(
    LocalizedApp(
      home: Scaffold(
        body: Align(
          alignment: Alignment.topLeft,
          child: ListenableBuilder(
            listenable: Listenable.merge([session, ink, ToolSettings.shared]),
            builder: (context, _) => stampActions
                ? StampActions(session: session)
                : SelectOptions(session: session),
          ),
        ),
      ),
    ),
  );
  return session;
}

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);
  setUp(() {
    Library.shared = Library.sample();
    ScoreInk.clearCache();
    ToolSettings.shared.fromJson(const {});
  });

  testWidgets('the strip picks Ink or Printed music, then Box or Lasso', (
    tester,
  ) async {
    final s = await _pump(tester);
    expect(find.text('Draw a box around ink to select it.'), findsOneWidget);
    await tester.tap(find.byTooltip('Lasso'));
    await tester.pump();
    expect(ToolSettings.shared.lasso, isTrue);
    expect(find.text('Draw around ink to select it.'), findsOneWidget);
    expect(find.byTooltip('Copy'), findsNothing);

    await tester.tap(find.byTooltip('Printed music'));
    await tester.pump();
    expect(s.printed, isTrue);
    expect(find.byTooltip('Lasso'), findsNothing);
    expect(
      find.text('Draw a box over the printed music to copy it.'),
      findsOneWidget,
    );
  });

  testWidgets('chosen ink gets its actions, and recolors from the swatches', (
    tester,
  ) async {
    final s = await _pump(tester);
    s.update(() {
      s.inkPage = 0;
      s.inkSelection = {1};
    });
    await tester.pump();
    expect(find.text('Drag the selection to move it.'), findsOneWidget);
    for (final t in ['Copy', 'Cut', 'Delete', 'Save as stamp', 'Color']) {
      expect(find.byTooltip(t), findsOneWidget, reason: t);
    }

    await tester.tap(find.byTooltip('Color'));
    await tester.pump();
    await tester.tap(
      find.byWidgetPredicate((w) => w is ColorDot && w.color == quickColors[1]),
    );
    await tester.pump();
    final items = s.ink!.on(0);
    expect(items[1].color, quickColors[1]);
    expect(items[0].color, isNot(quickColors[1]));

    await tester.tap(find.byTooltip('Delete'));
    await tester.pump();
    expect(s.ink!.on(0), hasLength(1));
    expect(s.inkSelection, isEmpty);
    expect(find.byTooltip('Copy'), findsNothing);
  });

  for (final stamp in [false, true]) {
    testWidgets('chosen ${stamp ? 'stamps' : 'ink'} can take any color, as '
        'one undo step', (tester) async {
      final s = await _pump(tester, stampActions: stamp);
      s.update(() {
        s.inkPage = 0;
        s.inkSelection = {1};
      });
      await tester.pump();
      if (!stamp) {
        await tester.tap(find.byTooltip('Color'));
        await tester.pump();
      }
      final ink = s.ink!;
      final before = ink.checkpoint();
      Future<void> pick(int i) async {
        await tester.tap(
          find.bySemanticsLabel('#${hexOf(ColorGrid.colors[i])}'),
        );
        await tester.pump();
        expect(ink.on(0)[1].color, ColorGrid.colors[i]);
      }

      await tester.tap(find.byTooltip('More colors'));
      await tester.pump();
      await pick(20);
      await pick(30);
      expect(ink.checkpoint(), before + 1);
      expect(ink.on(0)[0].color, _stroke(0).color);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump();
      expect(find.byType(ColorGrid), findsNothing);
      expect(s.inkSelection, {1});

      // Opened again, it is a step of its own.
      await tester.tap(find.byTooltip('More colors'));
      await tester.pump();
      await pick(40);
      expect(ink.checkpoint(), before + 2);
      ink.undo();
      expect(ink.on(0)[1].color, ColorGrid.colors[30]);
      ink.undo();
      expect(ink.on(0)[1].color, _stroke(0).color);
    });
  }

  testWidgets('once a selection has been moved, the how-to hints go', (
    tester,
  ) async {
    ToolSettings.shared.selectHintSeen = true;
    final s = await _pump(tester);
    expect(find.text('Draw a box around ink to select it.'), findsNothing);
    s.update(() => s.copiedInk = [_stroke(0.2)]);
    await tester.pump();
    expect(find.text('Copied. Tap where to paste it (any page).'), findsOne);
  });

  testWidgets('copied printed music is only spoken of under Printed music', (
    tester,
  ) async {
    final s = await _pump(tester);
    s.update(() {
      s
        ..printed = true
        ..copied = (page: 0, rect: const Rect.fromLTRB(0.1, 0.1, 0.4, 0.2));
    });
    await tester.pump();
    final l10n = AppLocalizationsEn();
    expect(find.text(l10n.annotationSelectPrintedCopied), findsOneWidget);
    s.update(() => s.printed = false);
    await tester.pump();
    expect(find.text(l10n.annotationSelectPrintedCopied), findsNothing);
  });

  testWidgets('ink in several colors saved as a stamp keeps them; in one, it '
      'takes the stamp color', (tester) async {
    for (final several in [true, false]) {
      final s = await _pump(tester);
      if (several) {
        s.ink!.setPage(0, [
          _stroke(0.2),
          _stroke(0.6).recoloured(quickColors[1]),
        ]);
      }
      s.update(() {
        s.inkPage = 0;
        s.inkSelection = {0, 1};
      });
      await tester.pump();
      await tester.tap(find.byTooltip('Save as stamp'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'Two lines');
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      final colors = {
        for (final i in stampInk(s.stamp, Offset.zero, quickColors[2], 0))
          i.color,
      };
      expect(
        colors,
        several ? {const Color(0xFF111111), quickColors[1]} : {quickColors[2]},
      );
      CustomStamps.shared.remove(s.stamp);
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('Printed music ends the note being typed, keeping it', (
    tester,
  ) async {
    final s = await _pump(tester);
    const note = InkItem(
      kind: InkKind.text,
      layer: 0,
      color: Color(0xFF111111),
      width: 18,
      points: [Offset(0.4, 0.4)],
      text: 'dolce',
    );
    s.ink!.add(0, note);
    s.startText(TextEdit.open(s.ink!, 0, note));
    s.textEdit!.controller.text = 'dolcissimo';
    await tester.pump();
    await tester.tap(find.byTooltip('Printed music'));
    await tester.pump();
    expect(s.printed, isTrue);
    expect(s.textEdit, isNull);
    expect(s.ink!.on(0).last.text, 'dolcissimo');
  });
}
