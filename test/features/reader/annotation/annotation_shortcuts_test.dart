import 'package:encore_sheets/core/sample_data/sample_library.dart';
import 'package:encore_sheets/features/reader/annotation/annotation_session.dart';
import 'package:encore_sheets/features/reader/annotation/annotation_shortcuts.dart';
import 'package:encore_sheets/features/reader/annotation/ink/ink_model.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../helpers/localized_app.dart';

const _line = InkItem(
  kind: InkKind.pen,
  layer: 0,
  color: Color(0xFF000000),
  width: 2,
  points: [Offset(0.2, 0.5), Offset(0.8, 0.5)],
);

Future<void> _pump(
  WidgetTester tester,
  AnnotationSession s, {
  bool field = false,
}) => tester.pumpWidget(
  LocalizedApp(
    home: Scaffold(
      body: ListenableBuilder(
        listenable: s,
        builder: (context, child) =>
            CallbackShortcuts(bindings: annotationShortcuts(s), child: child!),
        child: Focus(
          autofocus: !field,
          child: field ? const TextField(autofocus: true) : const SizedBox(),
        ),
      ),
    ),
  ),
);

Future<void> _press(
  WidgetTester tester,
  LogicalKeyboardKey key, {
  bool control = false,
  bool shift = false,
}) async {
  if (control) await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
  if (shift) await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
  await tester.sendKeyEvent(key);
  if (shift) await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
  if (control) await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
  await tester.pump();
}

void main() {
  setUp(() {
    Library.shared = Library.sample();
    ScoreInk.clearCache();
  });

  testWidgets('Ctrl+Z undoes, Ctrl+Shift+Z and Ctrl+Y redo', (tester) async {
    final ink = ScoreInk.of(7)..add(0, _line);
    final s = AnnotationSession()..ink = ink;
    await _pump(tester, s);

    await _press(tester, LogicalKeyboardKey.keyZ, control: true);
    expect(ink.on(0), isEmpty);
    await _press(tester, LogicalKeyboardKey.keyZ, control: true, shift: true);
    expect(ink.on(0), hasLength(1));
    await _press(tester, LogicalKeyboardKey.keyZ, control: true);
    await _press(tester, LogicalKeyboardKey.keyY, control: true);
    expect(ink.on(0), hasLength(1));
  });

  testWidgets('Delete and Backspace delete the chosen ink', (tester) async {
    final ink = ScoreInk.of(8)
      ..add(0, _line)
      ..add(0, _line);
    final s = AnnotationSession()
      ..ink = ink
      ..tool = AnnotationTool.select;
    await _pump(tester, s);

    // Nothing chosen: nothing goes.
    await _press(tester, LogicalKeyboardKey.delete);
    expect(ink.on(0), hasLength(2));

    s.selectPlaced(0, {1});
    await tester.pump();
    await _press(tester, LogicalKeyboardKey.delete);
    expect(ink.on(0), hasLength(1));
    expect(s.inkSelection, isEmpty);

    s.selectPlaced(0, {0});
    await tester.pump();
    await _press(tester, LogicalKeyboardKey.backspace);
    expect(ink.on(0), isEmpty);
  });

  testWidgets('a focused text field keeps Ctrl+Z', (tester) async {
    final ink = ScoreInk.of(9)..add(0, _line);
    final s = AnnotationSession()..ink = ink;
    await _pump(tester, s, field: true);
    await tester.pump();

    await _press(tester, LogicalKeyboardKey.keyZ, control: true);
    expect(ink.on(0), hasLength(1));
  });

  test('undo keeps the same mark chosen when another one goes or returns', () {
    InkItem dot(double x) => InkItem(
      kind: InkKind.pen,
      layer: 0,
      color: const Color(0xFF000000),
      width: 2,
      points: [Offset(x, 0.5)],
    );
    final ink = ScoreInk.of(77)..setPage(0, [dot(0.1), dot(0.2), dot(0.3)]);
    ink.setPage(0, [ink.on(0)[1], ink.on(0)[2]]);
    final s = AnnotationSession()
      ..ink = ink
      ..inkPage = 0
      ..inkSelection = {0};
    addTearDown(s.dispose);
    s.undo();
    expect(ink.on(0)[s.inkSelection.single].points.single.dx, 0.2);
  });
}
