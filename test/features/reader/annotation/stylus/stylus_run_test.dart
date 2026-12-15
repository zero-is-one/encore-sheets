import 'package:encore_sheets/core/sample_data/sample_library.dart';
import 'package:encore_sheets/features/reader/annotation/annotation_session.dart';
import 'package:encore_sheets/features/reader/annotation/drawing_presets.dart';
import 'package:encore_sheets/features/reader/annotation/ink/ink_model.dart';
import 'package:encore_sheets/features/reader/annotation/rail/tool_settings.dart';
import 'package:encore_sheets/features/reader/annotation/stylus/stylus_run.dart';
import 'package:encore_sheets/features/reader/settings/stylus_actions.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late AnnotationSession s;
  setUp(() {
    Library.shared = Library.sample();
    ScoreInk.clearCache();
    ToolSettings.shared.fromJson(const {});
    AnnotationSession.presets
      ..clear()
      ..addAll(startingPresets())
      ..add(AnnotationSession.presets[2].copy(name: 'Last flat'));
    s = AnnotationSession()..ink = ScoreInk.of(3);
  });

  test('Pen / eraser goes to the eraser and back to the same pen', () {
    s.tapPen(1);
    s.run(StylusAction.penOrEraser);
    expect(s.tool, AnnotationTool.eraser);
    s.run(StylusAction.penOrEraser);
    expect(s.tool, AnnotationTool.pencil);
    expect(AnnotationSession.penIndex, 1);
  });

  test('Show pens opens the pens with one in hand, then closes them', () {
    s.choose(AnnotationTool.eraser);
    s.run(StylusAction.showPens);
    expect(s.penManagerOpen, isTrue);
    expect(s.tool, AnnotationTool.pencil);
    s.run(StylusAction.showPens);
    expect(s.penManagerOpen, isFalse);
  });

  test('the flat pens and the eraser stay in hand', () {
    s.run(StylusAction.firstFlatPen);
    expect(AnnotationSession.penIndex, 2);
    s.run(StylusAction.lastFlatPen);
    expect(AnnotationSession.penIndex, 4);
    s.run(StylusAction.eraser);
    s.run(StylusAction.eraser);
    expect(s.tool, AnnotationTool.eraser);
  });

  test('Previous tool swaps between the last two tools or pens', () {
    s.tapPen(1);
    s.run(StylusAction.previousTool);
    expect(AnnotationSession.penIndex, 0);
    s.choose(AnnotationTool.shapes);
    s.run(StylusAction.previousTool);
    expect(s.tool, AnnotationTool.pencil);
    expect(AnnotationSession.penIndex, 0);
    s.run(StylusAction.previousTool);
    expect(s.tool, AnnotationTool.shapes);
  });

  test('Undo takes back the last stroke', () {
    s.ink!.add(
      0,
      const InkItem(
        kind: InkKind.pen,
        layer: 0,
        color: Color(0xFF000000),
        width: 2,
        points: [Offset(0.2, 0.5), Offset(0.8, 0.5)],
      ),
    );
    final n = s.ink!.on(0).length;
    s.run(StylusAction.undo);
    expect(s.ink!.on(0), hasLength(n - 1));
  });
}
