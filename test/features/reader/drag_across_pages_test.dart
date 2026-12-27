import 'package:encore_sheets/core/library/library.dart';
import 'package:encore_sheets/features/reader/annotation/annotation_canvas.dart';
import 'package:encore_sheets/features/reader/annotation/annotation_session.dart';
import 'package:encore_sheets/features/reader/annotation/ink/ink_canvas.dart';
import 'package:encore_sheets/features/reader/annotation/ink/ink_carry.dart';
import 'package:encore_sheets/features/reader/annotation/ink/ink_model.dart';
import 'package:encore_sheets/features/reader/annotation/ink/ink_painter.dart';
import 'package:encore_sheets/features/reader/annotation/ink/text_edit.dart';
import 'package:encore_sheets/features/reader/annotation/ink/text_editor.dart';
import 'package:encore_sheets/features/reader/annotation/rail/tool_settings.dart';
import 'package:encore_sheets/features/reader/marks/action_buttons_editor.dart';
import 'package:encore_sheets/features/reader/marks/link_marker.dart';
import 'package:encore_sheets/features/reader/marks/mark_chip.dart';
import 'package:encore_sheets/features/reader/marks/page_marks_layer.dart';
import 'package:encore_sheets/features/reader/marks/score_marks.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/localized_app.dart';

/// Two pages side by side with a gap, each clipped to its own box, the
/// second of another shape and, with [crop], showing only its right half.
Future<void> _spread(
  WidgetTester tester,
  Widget Function(int page) page, {
  bool crop = false,
}) => tester.pumpWidget(
  LocalizedApp(
    home: Material(
      child: Stack(
        textDirection: TextDirection.ltr,
        children: [
          Positioned.fromRect(
            rect: _left,
            child: ClipRect(child: page(0)),
          ),
          Positioned.fromRect(
            rect: _right,
            child: ClipRect(
              child: crop
                  ? OverflowBox(
                      alignment: Alignment.centerRight,
                      minWidth: _right.width * 2,
                      maxWidth: _right.width * 2,
                      child: page(1),
                    )
                  : page(1),
            ),
          ),
        ],
      ),
    ),
  ),
);

const _left = Rect.fromLTWH(20, 50, 360, 500);
const _right = Rect.fromLTWH(400, 50, 380, 500);

Offset _on(Rect page, Offset at) =>
    page.topLeft + Offset(at.dx * page.width, at.dy * page.height);

Matcher _near(Offset at, [double by = 0.01]) =>
    isA<Offset>().having((o) => (o - at).distance, 'distance', lessThan(by));

InkItem _item(InkKind kind, List<Offset> points, {String text = ''}) => InkItem(
  kind: kind,
  layer: 0,
  color: const Color(0xFF111111),
  width: kind == InkKind.pen ? 4 : 36,
  points: points,
  text: text,
);

void main() {
  group('ink', () {
    late ScoreInk ink;
    late AnnotationSession s;

    setUp(() {
      Library.shared = Library.sample();
      ScoreInk.clearCache();
      InkCanvas.stylusSeen = false;
      ToolSettings.shared.fromJson(const {});
      ink = ScoreInk.of(3)
        ..aspectOf = (p) =>
            p == 0 ? _left.width / _left.height : _right.width / _right.height;
      s = AnnotationSession()..ink = ink;
    });
    tearDown(() => ink.aspectOf = null);

    Future<void> pump(WidgetTester tester) => _spread(
      tester,
      (p) => AnnotationCanvas(
        session: s,
        ink: ink,
        marks: ScoreMarks.empty(3),
        page: p,
      ),
    );

    testWidgets('a selection goes to the other page, in one undo step', (
      tester,
    ) async {
      s.tool = AnnotationTool.select;
      final stroke = _item(InkKind.pen, const [
        Offset(0.4, 0.5),
        Offset(0.6, 0.5),
      ]);
      final stays = _item(InkKind.pen, const [
        Offset(0.1, 0.1),
        Offset(0.2, 0.1),
      ]);
      final there = _item(InkKind.pen, const [
        Offset(0.1, 0.9),
        Offset(0.2, 0.9),
      ]);
      ink
        ..add(0, stroke)
        ..add(0, stays)
        ..add(1, there);
      await pump(tester);
      final g = await tester.startGesture(_on(_left, const Offset(0.5, 0.5)));
      // Half over the edge: both pages show it, and it's still this one's.
      await g.moveTo(_on(_left, const Offset(0.97, 0.5)));
      await tester.pump();
      expect(
        find.byWidgetPredicate(
          (w) => w is CustomPaint && w.painter is CarriedInkPainter,
        ),
        findsOneWidget,
      );
      await g.moveTo(_on(_right, const Offset(0.3, 0.7)));
      await tester.pump();
      await g.up();
      await tester.pump();
      expect(ink.on(0), [stays]);
      expect(ink.on(1), hasLength(2));
      final moved = ink.on(1).last.points;
      expect(moved.first, _near(const Offset(0.2, 0.7)));
      expect(moved.last, _near(const Offset(0.4, 0.7)));
      expect(s.inkPage, 1);
      expect(s.inkSelection, {1});
      expect(s.carried.value, isNull);

      s.undo();
      expect(ink.on(0), [stroke, stays]);
      expect(ink.on(1), [there]);
      expect(s.inkSelection, isEmpty);
      s.redo();
      expect(ink.on(0), [stays]);
      expect(ink.on(1), hasLength(2));
      expect(tester.takeException(), isNull);
    });

    testWidgets('let go in the gap it stays on its page', (tester) async {
      s.tool = AnnotationTool.select;
      ink.add(
        0,
        _item(InkKind.pen, const [Offset(0.4, 0.5), Offset(0.6, 0.5)]),
      );
      await pump(tester);
      final g = await tester.startGesture(_on(_left, const Offset(0.5, 0.5)));
      await g.moveTo(const Offset(390, 300));
      await g.up();
      await tester.pump();
      expect(ink.on(0), hasLength(1));
      expect(ink.on(1), isEmpty);
    });

    testWidgets('ink let go off the pages stays in reach on the last one', (
      tester,
    ) async {
      s.tool = AnnotationTool.select;
      final stroke = _item(InkKind.pen, const [
        Offset(0.4, 0.5),
        Offset(0.6, 0.5),
      ]);
      ink
        ..add(0, _item(InkKind.pen, const [Offset(0.1, 0.1), Offset(0.2, 0.1)]))
        ..add(0, stroke);
      await pump(tester);
      Future<void> drag(Offset from, List<Offset> to) async {
        final g = await tester.startGesture(from);
        for (final at in to) {
          await g.moveTo(at);
          await tester.pump();
        }
        await g.up();
        await tester.pump();
      }

      // Under its own page.
      final from = _on(_left, const Offset(0.5, 0.5));
      await drag(from, [_on(_left, const Offset(0.5, 1.09))]);
      expect(ink.on(0), hasLength(2));
      expect(ink.on(0).last.points.first, _near(const Offset(0.4, 1)));
      s.undo();
      await tester.pump();
      // Across the other page, into the margin past it.
      await drag(from, [
        _on(_right, const Offset(0.5, 0.5)),
        _on(_right, const Offset(1.04, 0.5)),
      ]);
      expect(ink.on(0), hasLength(1));
      expect(ink.on(1).single.points.first, _near(const Offset(0.9, 0.5)));
      expect(ink.on(1).single.points.last, _near(const Offset(1.1, 0.5)));

      // And a new stamp.
      s
        ..inkSelection = {}
        ..tool = AnnotationTool.stamps
        ..stamp = 'smufl:dynamicMF';
      await tester.pump();
      await drag(_on(_left, const Offset(0.5, 0.3)), [
        _on(_left, const Offset(0.5, -0.08)),
      ]);
      final stamp = ink.on(0).last;
      expect(stamp.kind, InkKind.stamp);
      expect(stamp.boundsOn(ink.aspectOn(0)).center.dy, closeTo(0, 1e-6));
      await tester.pump(const Duration(seconds: 1));
    });

    testWidgets('a page gone under a drag leaves its ink as it was', (
      tester,
    ) async {
      final stroke = _item(InkKind.pen, const [
        Offset(0.4, 0.5),
        Offset(0.6, 0.5),
      ]);
      ink.add(0, stroke);
      var lifted = 0;
      s.onStylusUp = () => lifted++;
      for (final tool in [
        AnnotationTool.select,
        AnnotationTool.stamps,
        AnnotationTool.pencil,
      ]) {
        s
          ..tool = tool
          ..inkSelection = {}
          ..stamp = 'smufl:dynamicMF';
        await pump(tester);
        final g = await tester.startGesture(
          _on(_left, Offset(0.5, tool == AnnotationTool.select ? 0.5 : 0.7)),
          kind: PointerDeviceKind.stylus,
        );
        if (tool != AnnotationTool.pencil) {
          await g.moveTo(_on(_left, const Offset(0.5, 0.6)));
        }
        await tester.pump();
        await tester.pumpWidget(const SizedBox());
        await g.moveTo(_on(_left, const Offset(0.6, 0.6)));
        await g.moveTo(_on(_left, const Offset(0.7, 0.6)));
        await tester.pump();
        await g.up();
        await tester.pump();
        expect(tester.takeException(), isNull);
        expect(s.carried.value, isNull);
        if (tool != AnnotationTool.pencil) expect(ink.on(0), [stroke]);
      }
      expect(ink.on(0), hasLength(2));
      expect((lifted, s.stylusDown), (3, false));
      await tester.pump(const Duration(seconds: 1));
    });

    testWidgets('a move the system takes back leaves both pages', (
      tester,
    ) async {
      s.tool = AnnotationTool.select;
      ink.add(
        0,
        _item(InkKind.pen, const [Offset(0.4, 0.5), Offset(0.6, 0.5)]),
      );
      await pump(tester);
      final g = await tester.startGesture(_on(_left, const Offset(0.5, 0.5)));
      await g.moveTo(_on(_right, const Offset(0.5, 0.5)));
      await g.cancel();
      await tester.pump();
      expect(ink.on(0).single.points.first, const Offset(0.4, 0.5));
      expect(ink.on(1), isEmpty);
      expect(s.carried.value, isNull);
    });

    testWidgets('a new stamp lands on the page it is slid to', (tester) async {
      s
        ..tool = AnnotationTool.stamps
        ..stamp = 'smufl:dynamicMF';
      await pump(tester);
      final to = _on(_left, const Offset(0.7, 0.4));
      final g = await tester.startGesture(
        _on(_right, const Offset(0.2, 0.4)),
        kind: PointerDeviceKind.mouse,
      );
      await g.moveTo(to);
      await tester.pump();
      await g.up();
      await tester.pump();
      expect(ink.on(1), isEmpty);
      expect(ink.on(0).single.points.single, _near(const Offset(0.7, 0.4)));
    });

    testWidgets('a note being typed is dragged to the other page', (
      tester,
    ) async {
      s.tool = AnnotationTool.text;
      final note = _item(InkKind.text, const [Offset(0.4, 0.4)], text: 'dolce');
      ink.add(0, note);
      await pump(tester);
      s.startText(TextEdit.open(ink, 0, note));
      await tester.pump();
      await tester.pump();
      final box = tester.getRect(find.byType(TextField));
      await tester.timedDragFrom(
        box.center,
        const Offset(380, 60),
        const Duration(milliseconds: 200),
      );
      await tester.pump();
      await tester.pump();
      expect(s.textEdit!.page, 1);
      expect(find.byType(TextEditor), findsOneWidget);
      expect(s.textEdit!.focus.hasFocus, isTrue);
      // Typing goes on.
      expect(tester.testTextInput.hasAnyClients, isTrue);
      expect(
        tester.getRect(find.byType(TextField)).center,
        _near(box.center + const Offset(380, 60), 8),
      );
      await tester.enterText(find.byType(TextField), 'dolcissimo');
      s.finishText();
      await tester.pump();
      expect(ink.on(0), isEmpty);
      expect(ink.on(1).single.text, 'dolcissimo');
      // One step back: where it was, open to edit.
      s.undo();
      await tester.pump();
      await tester.pump();
      expect(ink.on(0), [note]);
      expect(ink.on(1), isEmpty);
      expect(tester.takeException(), isNull);
    });
  });

  testWidgets('a note whose edit ends while it is dragged stays in reach', (
    tester,
  ) async {
    Library.shared = Library.sample();
    ScoreInk.clearCache();
    final ink = ScoreInk.of(3);
    final note = _item(InkKind.text, const [Offset(0.4, 0.4)], text: 'dolce');
    ink.add(0, note);
    final s = AnnotationSession()
      ..ink = ink
      ..tool = AnnotationTool.text;
    await _spread(
      tester,
      (p) => AnnotationCanvas(
        session: s,
        ink: ink,
        marks: ScoreMarks.empty(3),
        page: p,
      ),
    );
    s.startText(TextEdit.open(ink, 0, note));
    await tester.pump();
    await tester.pump();
    final g = await tester.startGesture(
      tester.getCenter(find.byType(TextField)),
    );
    for (var i = 0; i < 4; i++) {
      await g.moveBy(const Offset(95, 0));
      await tester.pump();
    }
    expect(s.textEdit!.draft.points.single.dx, greaterThan(1));
    // Escape, a pedal, the app going to the background.
    s.finishText();
    await tester.pump();
    await g.up();
    await tester.pump();
    final landed = ink.on(0).single;
    expect(landed.boundsOn(ink.aspectOn(0)).center.dx, closeTo(1, 1e-6));
    expect(landed.points.single.dy, closeTo(0.4, 0.01));
    expect(ink.on(1), isEmpty);
    expect(tester.takeException(), isNull);
  });

  group('Buttons editor', () {
    Future<ActionButtonsEditor> pump(
      WidgetTester tester,
      ScoreMarks marks, {
      bool crop = false,
    }) async {
      final e = ActionButtonsEditor(marks);
      await _spread(
        tester,
        crop: crop,
        (p) => PageMarksLayer(
          marks: marks,
          page: p,
          halfPage: false,
          editor: e,
          onJump: (_) {},
          onButton: (_) {},
        ),
      );
      return e;
    }

    PageButton button(Offset at) =>
        PageButton(page: 0, at: at, label: 'x', action: ButtonAction.tempo);

    testWidgets('a button goes to the other page and back in one drag', (
      tester,
    ) async {
      final marks = ScoreMarks.empty(1);
      final b = button(const Offset(0.5, 0.5));
      marks.buttons.add(b);
      final e = await pump(tester, marks);
      final chip = find.byType(MarkChip);
      final g = await tester.startGesture(tester.getCenter(chip));
      await g.moveBy(const Offset(30, 0));
      await tester.pump();
      await g.moveBy(const Offset(330, 50));
      await tester.pump();
      expect(b.page, 1);
      await g.moveBy(const Offset(-330, 0));
      await tester.pump();
      expect(b.page, 0);
      await g.moveBy(const Offset(330, 0));
      await g.up();
      await tester.pump();
      expect(b.page, 1);
      expect(chip, findsOneWidget);
      expect(_right.contains(tester.getCenter(chip)), isTrue);
      // The new page's own from here on.
      await tester.drag(chip, const Offset(0, 60));
      await tester.pump();
      expect(b.page, 1);
      e
        ..undo()
        ..undo();
      expect(marks.buttons.single.page, 0);
      expect(marks.buttons.single.at, _near(const Offset(0.5, 0.5)));
    });

    testWidgets('a button whose page is turned away mid-drag is kept', (
      tester,
    ) async {
      final marks = ScoreMarks.empty(1);
      final b = button(const Offset(0.5, 0.5));
      marks.buttons.add(b);
      final e = await pump(tester, marks);
      final chip = find.byType(MarkChip);
      final g = await tester.startGesture(tester.getCenter(chip));
      await g.moveBy(const Offset(30, 0));
      await tester.pump();
      await g.moveBy(const Offset(330, 50));
      await tester.pump();
      expect(b.page, 1);
      final saved = marks.revision;

      Widget layer(int p) => PageMarksLayer(
        marks: marks,
        page: p,
        halfPage: false,
        editor: e,
        onJump: (_) {},
        onButton: (_) {},
      );
      await _spread(tester, (p) => p == 0 ? const SizedBox() : layer(p));
      expect(marks.revision, saved + 1);
      await g.up();
      await tester.pump();
      expect(marks.revision, saved + 1);
      // Back on the first page, nothing is left of it there.
      await _spread(tester, layer);
      expect(chip, findsOneWidget);
      expect(_right.contains(tester.getCenter(chip)), isTrue);
    });

    testWidgets("a jump's two ends each go to the other page", (tester) async {
      final marks = ScoreMarks.empty(1);
      final l = JumpLink(
        label: 'D.S.',
        from: 0,
        at: const Offset(0.5, 0.3),
        to: 0,
        landing: const Offset(0.5, 0.7),
      );
      marks.links.add(l);
      await pump(tester, marks);
      Finder end({required bool landing}) => find.byWidgetPredicate(
        (w) => w is LinkMarker && w.landing == landing,
      );
      await tester.drag(end(landing: true), const Offset(380, 0));
      await tester.pump();
      expect((l.from, l.to), (0, 1));
      await tester.drag(end(landing: false), const Offset(380, 0));
      await tester.pump();
      expect((l.from, l.to), (1, 1));
      expect(find.byType(LinkMarker), findsNWidgets(2));
    });

    testWidgets('a cropped page takes only what is over what it shows', (
      tester,
    ) async {
      final marks = ScoreMarks.empty(1);
      final b = button(const Offset(0.7, 0.5));
      marks.buttons.add(b);
      await pump(tester, marks, crop: true);
      final chip = find.byType(MarkChip);
      // The gap, where the other page's hidden half lies.
      await tester.drag(chip, const Offset(118, 0));
      await tester.pump();
      expect(b.page, 0);
      await tester.dragFrom(tester.getCenter(chip), const Offset(200, 0));
      await tester.pump();
      expect(b.page, 1);
      expect(b.at.dx, greaterThan(0.5));
    });
  });

  testWidgets('a note being typed hides on its own page, not on a copy of it', (
    tester,
  ) async {
    Library.shared = Library.sample();
    ScoreInk.clearCache();
    final note = _item(InkKind.text, const [Offset(0.4, 0.4)], text: 'dolce');
    final ink = ScoreInk.of(3)
      ..add(0, note)
      ..remapPages([0, 0]);
    final s = AnnotationSession()
      ..ink = ink
      ..tool = AnnotationTool.text;
    await _spread(tester, (p) => InkLayer(ink: ink, page: p, session: s));
    List<int> shown() => [
      for (final w in tester.widgetList<CustomPaint>(find.byType(CustomPaint)))
        if (w.painter case final InkPainter p) p.items.length,
    ];
    expect(shown(), [1, 1]);
    s.startText(TextEdit.open(ink, 1, ink.on(1).single));
    await tester.pump();
    expect(shown(), [1, 0]);
    s.finishText();
    await tester.pump();
    expect(shown(), [1, 1]);
  });

  testWidgets('Undo while a button or a jump is dragged stays undone', (
    tester,
  ) async {
    final marks = ScoreMarks.empty(1)
      ..buttons.add(
        PageButton(
          page: 0,
          at: const Offset(0.5, 0.2),
          label: 'x',
          action: ButtonAction.tempo,
        ),
      )
      ..links.add(
        JumpLink(label: '1', from: 0, at: const Offset(0.5, 0.8), to: 5),
      );
    final e = ActionButtonsEditor(marks);
    await _spread(
      tester,
      (p) => PageMarksLayer(
        marks: marks,
        page: p,
        halfPage: false,
        editor: e,
        onJump: (_) {},
        onButton: (_) {},
      ),
    );
    for (final (mark, at) in [
      (find.byType(MarkChip), () => marks.buttons.single.at),
      (find.byType(LinkMarker), () => marks.links.single.at),
    ]) {
      final before = at();
      final g = await tester.startGesture(tester.getCenter(mark));
      await g.moveBy(const Offset(0, 40));
      await g.moveBy(const Offset(0, 60));
      await tester.pump();
      expect(at().dy, greaterThan(before.dy));
      e.undo();
      await tester.pump();
      expect(at(), before);
      await g.moveBy(const Offset(0, 5));
      await g.up();
      await tester.pump();
      expect(at(), before);
    }
  });
}
