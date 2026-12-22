import 'package:encore_sheets/core/sample_data/sample_library.dart';
import 'package:encore_sheets/features/reader/annotation/annotation_session.dart';
import 'package:encore_sheets/features/reader/annotation/ink/ink_canvas.dart';
import 'package:encore_sheets/features/reader/annotation/ink/ink_model.dart';
import 'package:encore_sheets/features/reader/annotation/rail/tool_settings.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../helpers/localized_app.dart';

const _w = 400.0;
const _h = 500.0;

late ScoreInk _ink;
late AnnotationSession _s;
var _pointer = 300;

Future<Rect> _pump(WidgetTester tester, InkItem item) async {
  _ink = ScoreInk.of(6)..add(0, item);
  _s = AnnotationSession()
    ..ink = _ink
    ..tool = AnnotationTool.select;
  await tester.pumpWidget(
    LocalizedApp(
      home: Center(
        child: SizedBox(
          width: _w,
          height: _h,
          child: ListenableBuilder(
            listenable: _s,
            builder: (context, _) => InkCanvas(session: _s, ink: _ink, page: 0),
          ),
        ),
      ),
    ),
  );
  return tester.getRect(find.byType(InkCanvas));
}

Future<void> _tap(WidgetTester tester, Offset at) async {
  final id = _pointer++;
  await tester.sendEventToBinding(PointerDownEvent(pointer: id, position: at));
  await tester.sendEventToBinding(PointerUpEvent(pointer: id, position: at));
  await tester.pump();
}

const _stroke = InkItem(
  kind: InkKind.pen,
  layer: 0,
  color: Color(0xFF7C3AED),
  width: 3.3,
  opacity: 0.8,
  points: [Offset(0.2, 0.5), Offset(0.8, 0.5)],
);

void main() {
  late int pens;

  setUp(() {
    Library.shared = Library.sample();
    ScoreInk.clearCache();
    InkCanvas.stylusSeen = false;
    ToolSettings.shared.fromJson(const {});
    pens = AnnotationSession.presets.length;
  });

  tearDown(() {
    final p = AnnotationSession.presets;
    if (p.length > pens) p.removeRange(pens, p.length);
  });

  testWidgets('a double tap on a stamp chooses it to place again', (
    tester,
  ) async {
    final r = await _pump(
      tester,
      const InkItem(
        kind: InkKind.stamp,
        layer: 0,
        color: Color(0xFF111111),
        width: 40,
        points: [Offset(0.5, 0.5)],
        text: 'smufl:accidentalSharp',
      ),
    );
    await _tap(tester, r.center);
    expect(_s.tool, AnnotationTool.select);
    await _tap(tester, r.center);
    expect(_s.tool, AnnotationTool.stamps);
    expect(_s.stamp, 'smufl:accidentalSharp');
    expect(_s.optionsOpen, isFalse);
  });

  testWidgets('a double tap on a stroke of a new look adds its pen', (
    tester,
  ) async {
    final r = await _pump(tester, _stroke);
    await _tap(tester, r.center);
    await _tap(tester, r.center);
    expect(_s.tool, AnnotationTool.pencil);
    expect(AnnotationSession.presets.length, pens + 1);
    final pen = _s.pen;
    expect(pen.color, _stroke.color);
    expect(pen.width, _stroke.width);
    expect(pen.opacity, _stroke.opacity);
    expect(_s.penManagerOpen, isTrue);
  });

  testWidgets('a double tap on a stroke of a saved pen picks that pen', (
    tester,
  ) async {
    final saved = AnnotationSession.presets.first;
    final r = await _pump(
      tester,
      InkItem(
        kind: saved.flat ? InkKind.highlighter : InkKind.pen,
        layer: 0,
        color: saved.color,
        width: saved.width,
        opacity: saved.opacity,
        points: const [Offset(0.2, 0.5), Offset(0.8, 0.5)],
      ),
    );
    ToolSettings.shared.pen = AnnotationSession.presets.length - 1;
    await _tap(tester, r.center);
    await _tap(tester, r.center);
    expect(_s.tool, AnnotationTool.pencil);
    expect(AnnotationSession.presets.length, pens);
    expect(ToolSettings.shared.pen, 0);
  });

  testWidgets('two taps on different items, or one, take nothing up', (
    tester,
  ) async {
    final r = await _pump(tester, _stroke);
    await _tap(tester, r.center);
    expect(_s.tool, AnnotationTool.select);
    await _tap(tester, r.topLeft + const Offset(20, 20));
    await _tap(tester, r.center);
    expect(_s.tool, AnnotationTool.select);
  });

  const note = InkItem(
    kind: InkKind.text,
    layer: 0,
    color: Color(0xFF111111),
    width: 18,
    points: [Offset(0.5, 0.5)],
    text: '1',
  );

  testWidgets('a double tap on a one-character note opens it', (tester) async {
    final r = await _pump(tester, note);
    final c = note.boundsOn(_ink.aspectOn(0)).center;
    final at = r.topLeft + Offset(c.dx * _w, c.dy * _h);
    await _tap(tester, at);
    expect(_s.inkSelection, {0});
    await _tap(tester, at);
    expect(_s.textEdit, isNotNull);
    _s.finishText(select: false);
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('a jitter on a handle is no resize', (tester) async {
    final r = await _pump(tester, note);
    final b = note.boundsOn(_ink.aspectOn(0));
    await _tap(tester, r.topLeft + Offset(b.center.dx * _w, b.center.dy * _h));
    final steps = _ink.checkpoint();
    final corner = r.topLeft + Offset(b.right * _w + 6, b.bottom * _h + 6);
    for (final by in const [Offset(2, 1), Offset(30, 30)]) {
      final g = await tester.startGesture(corner);
      await g.moveBy(by);
      await g.up();
      await tester.pump();
      expect(_ink.checkpoint() != steps, by.dx > 10);
    }
  });
}
