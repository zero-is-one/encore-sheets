import 'package:encore_sheets/core/sample_data/sample_library.dart';
import 'package:encore_sheets/core/widgets/color_parts.dart';
import 'package:encore_sheets/features/reader/annotation/annotation_session.dart';
import 'package:encore_sheets/features/reader/annotation/color/color_picker.dart';
import 'package:encore_sheets/features/reader/annotation/color/color_views.dart';
import 'package:encore_sheets/features/reader/annotation/ink/ink_canvas.dart';
import 'package:encore_sheets/features/reader/annotation/ink/ink_model.dart';
import 'package:encore_sheets/features/reader/annotation/ink/text_edit.dart';
import 'package:encore_sheets/features/reader/annotation/ink/text_editor.dart';
import 'package:encore_sheets/features/reader/annotation/rail/text_look.dart';
import 'package:encore_sheets/features/reader/annotation/rail/tool_settings.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../helpers/localized_app.dart';

const _w = 400.0;
const _h = 500.0;

late ScoreInk _ink;
late AnnotationSession _s;
var _pointer = 200;

Future<Rect> _pump(WidgetTester tester) async {
  _ink = ScoreInk.of(6);
  _s = AnnotationSession()
    ..ink = _ink
    ..tool = AnnotationTool.text;
  await tester.pumpWidget(
    LocalizedApp(
      home: Material(
        child: Center(
          child: SizedBox(
            width: _w,
            height: _h,
            child: ListenableBuilder(
              listenable: _s,
              builder: (context, _) =>
                  InkCanvas(session: _s, ink: _ink, page: 0),
            ),
          ),
        ),
      ),
    ),
  );
  return tester.getRect(find.byType(InkCanvas));
}

Future<void> _press(WidgetTester tester, Offset from, [Offset? to]) async {
  final id = _pointer++;
  for (final e in <PointerEvent>[
    PointerDownEvent(pointer: id, position: from),
    if (to != null) PointerMoveEvent(pointer: id, position: to),
    PointerUpEvent(pointer: id, position: to ?? from),
  ]) {
    await tester.sendEventToBinding(e);
  }
  await tester.pump();
  await tester.pump();
}

void main() {
  setUp(() {
    Library.shared = Library.sample();
    ScoreInk.clearCache();
    InkCanvas.stylusSeen = false;
    ToolSettings.shared.fromJson(const {});
  });

  testWidgets('a tap opens an editor on the page; Done keeps the text, '
      'and Select picks it up', (tester) async {
    final r = await _pump(tester);
    await _press(tester, r.center);
    expect(find.byType(TextEditor), findsOneWidget);
    expect(_ink.on(0), isEmpty);
    await tester.enterText(find.byType(TextField), 'rit.\npoco');
    await tester.pump();
    await tester.tap(find.text('Done'));
    await tester.pump();
    expect(find.byType(TextEditor), findsNothing);
    final note = _ink.on(0).single;
    expect(note.text, 'rit.\npoco');
    expect(note.width, 18);
    // The tap is on the middle of the first line, at its start.
    final b = note.boundsOn(_w / _h);
    expect(b.left, lessThan(0.5));
    expect(b.top, lessThan(0.5));
    expect(_s.tool, AnnotationTool.select);
    expect(_s.inkSelection, {0});
    // One undo step.
    _s.undo();
    expect(_ink.on(0), isEmpty);
  });

  testWidgets('a press whose page goes before it lifts starts no note', (
    tester,
  ) async {
    final r = await _pump(tester);
    final press = await tester.startGesture(r.center);
    await tester.pumpWidget(const LocalizedApp(home: SizedBox()));
    await press.up();
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(_s.textEdit, isNull);
  });

  testWidgets('a note Undo opens again has the keyboard', (tester) async {
    final r = await _pump(tester);
    _ink.add(
      0,
      const InkItem(
        kind: InkKind.text,
        layer: 0,
        color: Color(0xFF111111),
        width: 40,
        points: [Offset(0.2, 0.2)],
        text: 'dolce',
      ),
    );
    await tester.pump();
    await _press(
      tester,
      r.topLeft + const Offset(_w * 0.2 + 10, _h * 0.2 + 10),
    );
    await tester.enterText(find.byType(TextField), 'dolce assai');
    await tester.pump();
    final typed = _s.textEdit;
    _s.undo();
    await tester.pump();
    await tester.pump();
    expect(_s.textEdit, isNot(same(typed)));
    expect(find.byType(TextEditor), findsOneWidget);
    expect(_s.textEdit!.focus.hasFocus, isTrue);
    tester.testTextInput.enterText('dolce e legato');
    await tester.pump();
    _s.finishText();
    await tester.pump();
    expect(_ink.on(0).single.text, 'dolce e legato');
  });

  testWidgets('a tap elsewhere only ends the text; an empty one leaves '
      'nothing', (tester) async {
    ToolSettings.shared.selectAfterCreate = false;
    final r = await _pump(tester);
    await _press(tester, r.center);
    expect(find.byType(TextEditor), findsOneWidget);
    await _press(tester, r.topLeft + const Offset(40, 40));
    expect(find.byType(TextEditor), findsNothing);
    expect(_ink.on(0), isEmpty);
    expect(_ink.canUndo, isFalse);
    // The next tap starts one.
    await _press(tester, r.topLeft + const Offset(40, 40));
    expect(find.byType(TextEditor), findsOneWidget);
  });

  testWidgets('the color popup opens over the note being typed', (
    tester,
  ) async {
    final r = await _pump(tester);
    await _press(tester, r.center);
    await tester.tap(find.byTooltip('Text color'));
    await tester.pump();
    await tester.tap(find.byTooltip('More colors'));
    await tester.pump();
    final picked = ColorGrid.colors[20];
    await tester.tap(find.bySemanticsLabel('#${hexOf(picked)}'));
    await tester.pump();
    expect(_s.textEdit!.look.color, picked);
    // Escape and a tap outside close the popup, not the note.
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pump();
    expect(find.byType(ColorPicker), findsNothing);
    expect(find.byType(TextEditor), findsOneWidget);
    await tester.tap(find.byTooltip('More colors'));
    await tester.pump();
    await tester.tapAt(const Offset(4, 4));
    await tester.pump();
    expect(find.byType(ColorPicker), findsNothing);
    expect(find.byType(TextEditor), findsOneWidget);
  });

  testWidgets('the format bar floats above the note and styles it', (
    tester,
  ) async {
    final r = await _pump(tester);
    await _press(tester, r.center);
    final note = TextEditor.boxOn(_s.textEdit!, r.size).shift(r.topLeft);
    final bold = find.byTooltip('Bold');
    expect(bold, findsOneWidget);
    expect(tester.getRect(bold).bottom, lessThan(note.top));
    await tester.tap(bold);
    await tester.pump();
    // A tap on the bar keeps the note open.
    expect(find.byType(TextEditor), findsOneWidget);
    expect(_s.textEdit!.draft.style.bold, isTrue);
    // Its popovers too: a fill, then the note is done.
    await tester.tap(find.byTooltip('Fill'));
    await tester.pump();
    await tester.tap(find.byTooltip('None'));
    await tester.pump();
    expect(find.byType(TextEditor), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'dolce');
    await tester.tap(find.text('Done'));
    await tester.pump();
    expect(_ink.on(0).single.style.bold, isTrue);
    expect(find.byTooltip('Bold'), findsNothing);
  });

  testWidgets('a drag sets the box', (tester) async {
    final r = await _pump(tester);
    await _press(tester, r.topLeft + const Offset(40, 40), r.center);
    final draft = _s.textEdit!.draft;
    expect(draft.style.fixedBox, isTrue);
    expect(draft.style.boxWidth, closeTo((_w / 2 - 40) / _w * 800, 0.5));
  });

  testWidgets('editing a note changes it, not the settings for new text', (
    tester,
  ) async {
    final r = await _pump(tester);
    _ink.add(
      0,
      const InkItem(
        kind: InkKind.text,
        layer: 0,
        color: Color(0xFF111111),
        width: 40,
        points: [Offset(0.2, 0.2)],
        text: 'dolce',
      ),
    );
    await tester.pump();
    final at = r.topLeft + const Offset(_w * 0.2 + 10, _h * 0.2 + 10);
    await _press(tester, at);
    expect(find.byType(TextEditor), findsOneWidget);
    final edit = _s.textEdit!;
    edit.look = edit.look.copyWith(bold: true, size: 60);
    await tester.pump();
    expect(ToolSettings.shared.bold, isFalse);
    expect(ToolSettings.shared.textSize, 18);
    _s.finishText();
    await tester.pump();
    final note = _ink.on(0).single;
    expect(note.style.bold, isTrue);
    expect(note.width, 60);
    expect(note.text, 'dolce');
    // Emptied, it goes, and undo brings it back.
    await _press(tester, at);
    await tester.enterText(find.byType(TextField), '');
    _s.finishText();
    await tester.pump();
    expect(_ink.on(0), isEmpty);
    _s.undo();
    expect(_ink.on(0).single.text, 'dolce');
  });

  testWidgets('picking a font closes the font list', (tester) async {
    final r = await _pump(tester);
    await _press(tester, r.center);
    await tester.tap(find.text('Caveat'));
    await tester.pump();
    final other = find.text('Lora');
    expect(other, findsOneWidget);
    await tester.tap(other);
    await tester.pump();
    expect(_s.textEdit!.draft.style.font, 'Lora');
    expect(find.text('Lora'), findsOneWidget); // on the bar's button only
    expect(find.byType(TextEditor), findsOneWidget);
  });

  testWidgets('a double tap with Select opens a note with its format bar', (
    tester,
  ) async {
    final r = await _pump(tester);
    _s.tool = AnnotationTool.select;
    _ink.add(
      0,
      const InkItem(
        kind: InkKind.text,
        layer: 0,
        color: Color(0xFF111111),
        width: 40,
        points: [Offset(0.2, 0.2)],
        text: 'dolce',
      ),
    );
    await tester.pump();
    final at = r.topLeft + const Offset(_w * 0.2 + 10, _h * 0.2 + 10);
    await _press(tester, at);
    expect(find.byType(TextEditor), findsNothing);
    expect(_s.inkSelection, {0});
    await _press(tester, at);
    expect(find.byType(TextEditor), findsOneWidget);
    expect(find.byTooltip('Bold'), findsOneWidget);
    expect(_s.textEdit!.controller.text, 'dolce');
  });

  for (final (kind, byEdge) in [
    (PointerDeviceKind.touch, false),
    (PointerDeviceKind.mouse, true),
  ]) {
    testWidgets('a ${kind.name} drags the note while it is typed', (
      tester,
    ) async {
      final r = await _pump(tester);
      await _press(tester, r.center);
      await tester.enterText(find.byType(TextField), 'dolce');
      await tester.pump();
      final before = TextEditor.boxOn(_s.textEdit!, r.size);
      final box = before.shift(r.topLeft);
      await tester.dragFrom(
        byEdge ? box.topLeft - const Offset(5, 5) : box.center,
        const Offset(-60, 80),
        kind: kind,
      );
      await tester.pump();
      // Still being typed, and moved with the pointer.
      expect(find.byType(TextEditor), findsOneWidget);
      expect(_s.textEdit!.focus.hasFocus, isTrue);
      final by =
          TextEditor.boxOn(_s.textEdit!, r.size).topLeft - before.topLeft;
      expect(by.dx, closeTo(-60, 0.5));
      expect(by.dy, closeTo(80, 0.5));
      _s.finishText();
      await tester.pump();
      expect(_ink.on(0).single.text, 'dolce');
      _s.undo();
      expect(_ink.on(0), isEmpty);
    });
  }

  testWidgets('a mouse drag over the letters selects them', (tester) async {
    final r = await _pump(tester);
    await _press(tester, r.center);
    await tester.enterText(find.byType(TextField), 'dolce');
    await tester.pump();
    final before = TextEditor.boxOn(_s.textEdit!, r.size);
    final box = before.shift(r.topLeft);
    await tester.dragFrom(
      box.centerLeft + const Offset(4, 0),
      Offset(box.width, 0),
      kind: PointerDeviceKind.mouse,
    );
    await tester.pump();
    expect(TextEditor.boxOn(_s.textEdit!, r.size), before);
    expect(_s.textEdit!.controller.selection.isCollapsed, isFalse);
  });

  testWidgets('Wrap in box before typing gives a box of the standard width', (
    tester,
  ) async {
    final r = await _pump(tester);
    for (final align in InkAlign.values) {
      ToolSettings.shared.textLook = TextLook(align: align);
      await _press(tester, r.center);
      final edit = _s.textEdit!;
      double anchor() {
        final b = edit.draft.boundsOn(_w / _h);
        return switch (align) {
          InkAlign.left => b.left,
          InkAlign.center => b.center.dx,
          InkAlign.right => b.right,
        };
      }

      final at = anchor();
      edit.look = edit.look.copyWith(autoSize: false);
      expect(edit.draft.style.boxWidth, TextLook.boxWidth);
      expect(edit.draft.style.boxHeight, isNull);
      expect(anchor(), closeTo(at, 1e-6), reason: '$align');
      _s.finishText();
    }
    // With words in it, a note keeps the box it has.
    ToolSettings.shared.textLook = const TextLook();
    await _press(tester, r.center);
    await tester.enterText(find.byType(TextField), 'dolce');
    final edit = _s.textEdit!;
    final width = edit.draft.boundsOn(_w / _h).width;
    edit.look = edit.look.copyWith(autoSize: false);
    expect(edit.draft.style.boxWidth, closeTo(width * 800, 1e-6));
    _s.finishText();
    await tester.pump();
  });

  for (final align in [InkAlign.right, InkAlign.center]) {
    test('a ${align.name} note stays put when its text ends in a space', () {
      final ink = ScoreInk.of(6)
        ..add(
          0,
          InkItem(
            kind: InkKind.text,
            layer: 0,
            color: const Color(0xFF111111),
            width: 18,
            points: const [Offset(0.4, 0.4)],
            text: 'rit.',
            style: InkStyle(align: align),
          ),
        );
      double side() {
        final b = ink.on(0).single.boundsOn(ink.aspectOn(0));
        return align == InkAlign.right ? b.right : b.center.dx;
      }

      final before = side();
      for (final text in ['poco rit. ', 'rit.  ']) {
        final edit = TextEdit.open(ink, 0, ink.on(0).single);
        edit.controller.text = text;
        edit
          ..commit()
          ..dispose();
        expect(ink.on(0).single.text, text.trimRight());
        expect(side(), closeTo(before, 1e-9));
      }
    });
  }
}
