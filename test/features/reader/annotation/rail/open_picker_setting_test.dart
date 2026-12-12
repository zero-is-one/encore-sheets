import 'package:encore_sheets/features/reader/annotation/annotation_session.dart';
import 'package:encore_sheets/features/reader/annotation/rail/tool_settings.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final t = ToolSettings.shared;
  tearDown(() => t.fromJson({}));

  test('by default Stamps opens its picker and Shapes does not', () {
    t.fromJson({});
    expect(t.stampsOpenPicker, isTrue);
    expect(t.shapesOpenPicker, isFalse);
    final s = AnnotationSession()..choose(AnnotationTool.stamps);
    expect(s.optionsOpen, isTrue);
    s.choose(AnnotationTool.shapes);
    expect(s.optionsOpen, isFalse);
    // Tapping the chosen Shapes again opens its picker.
    s.tapTool(AnnotationTool.shapes);
    expect(s.optionsOpen, isTrue);
  });

  test('the settings flip both, and are saved', () {
    t.fromJson({'stampsOpenPicker': false, 'shapesOpenPicker': true});
    final s = AnnotationSession()..choose(AnnotationTool.stamps);
    expect(s.optionsOpen, isFalse);
    s.choose(AnnotationTool.shapes);
    expect(s.optionsOpen, isTrue);
    expect(t.toJson()['stampsOpenPicker'], isFalse);
    expect(t.toJson()['shapesOpenPicker'], isTrue);
  });
}
