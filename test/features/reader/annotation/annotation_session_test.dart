import 'package:encore_sheets/features/reader/annotation/annotation_session.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('starts with one layer, Performance, taking new ink', () {
    final layers = AnnotationSession.layers;
    expect([for (final l in layers) l.name], ['Performance']);
    expect(layers.single.visible, isTrue);
    expect(AnnotationSession.activeLayer, 0);
    expect(AnnotationSession.activeLayerId, layers.single.id);
  });

  test('the default layer keeps id 0 for ink drawn before saving', () {
    final l = AnnotationSession.defaultLayer();
    expect(l.name, 'Performance');
    expect(l.id, 0);
  });
}
