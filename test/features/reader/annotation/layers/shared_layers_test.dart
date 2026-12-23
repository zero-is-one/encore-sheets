import 'package:encore_sheets/core/library/library.dart';
import 'package:encore_sheets/features/reader/annotation/ink/ink_model.dart';
import 'package:encore_sheets/features/reader/annotation/layers/score_layers.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

InkItem _on(int layer) => InkItem(
  kind: InkKind.pen,
  layer: layer,
  color: const Color(0xFF111111),
  width: 2,
  points: const [Offset(0.1, 0.1), Offset(0.2, 0.2)],
);

/// Preferences from before layers had groups or a drawing order.
const _old = {
  'layers': [
    {'id': 0, 'name': 'Performance', 'visible': true},
    {'id': 2, 'name': 'Teacher', 'visible': true},
    {'id': 5, 'name': 'Fingering', 'visible': false},
  ],
  'activeLayer': 1,
};

void main() {
  test("a copy of another device's version is one too", () {
    final kept = AnnotationLayer(
      'From iPad',
      id: AnnotationLayer.keptId('f' * 12),
    );
    final copies = [for (var i = 0; i < 20; i++) kept.copy().id];
    expect(copies.every(AnnotationLayer.isKept), isTrue);
    expect({...copies, kept.id}, hasLength(21));
    expect(AnnotationLayer.isKept(AnnotationLayer('Mine').copy().id), isFalse);
  });

  setUp(() {
    Library.shared = Library.sample();
    ScoreInk.clearCache();
    SharedLayers.reset();
  });
  tearDown(SharedLayers.reset);

  List<int> drawn(ScoreInk ink, List<int> layers) =>
      ink.drawOrder([for (final l in layers) _on(l)]);

  test('starts with one layer, Performance, taking new ink', () {
    final ink = ScoreInk.of(3);
    expect(ink.layers.single.name, 'Performance');
    // Ink drawn before layers were ever saved is on id 0.
    expect(ink.activeLayer.id, 0);
    expect(ink.activeLayer.visible, isTrue);
  });

  test('older preferences: every layer is shared, as it was', () {
    SharedLayers.fromJson(_old);
    final ink = ScoreInk.of(3);
    expect(ink.ownLayers, isEmpty);
    expect([for (final l in ink.layers) l.id], [0, 2, 5]);
    expect([for (final l in ink.layers) l.visible], [true, true, false]);
    expect(ink.activeLayer.name, 'Teacher');
  });

  test('older markings keep the order they were drawn in', () {
    SharedLayers.fromJson(_old);
    final ink = ScoreInk.of(3);
    expect(drawn(ink, [2, 0, 5, 2, 0]), [0, 1, 3, 4]);
    // Saved and read again, a new layer on top: still so.
    final added = AnnotationLayer('New');
    SharedLayers.addNew(added);
    SharedLayers.fromJson(SharedLayers.toJson());
    expect(drawn(ink, [added.id, 2, 0, 2]), [1, 2, 3, 0]);
  });

  test('the top layer is drawn last, a score’s own over the shared', () {
    final top = AnnotationLayer('Top');
    SharedLayers.addNew(top);
    final ink = ScoreInk.of(3);
    final own = AnnotationLayer('Anna');
    ink.addOwnLayer(own);
    expect(drawn(ink, [own.id, top.id, 0, own.id]), [2, 1, 0, 3]);
    own.visible = false;
    expect(drawn(ink, [own.id, top.id, 0]), [2, 1]);
  });

  test('a layer the open score lacks is never the active one', () {
    final bach = ScoreInk.of(3);
    final anna = AnnotationLayer('Anna');
    bach.addOwnLayer(anna);
    SharedLayers.chosen = anna.id;
    expect(bach.activeLayer, anna);
    final canon = ScoreInk.of(4);
    expect(canon.activeLayer.name, 'Performance');
    // Back on the first score it's taken up again.
    expect(bach.activeLayer, anna);
    // A score left with no layers at all gets one, saved with its ink.
    SharedLayers.all.clear();
    expect(canon.activeLayer.name, 'Layer 1');
    expect(canon.ownLayers, hasLength(1));
  });

  test('new ids are large and differ', () {
    final ids = {for (var i = 0; i < 1000; i++) AnnotationLayer.newId()};
    expect(ids, hasLength(1000));
    expect(ids.every((i) => i > 1 << 40 && i < 1 << 53), isTrue);
  });

  test('layers from another device are added once, not deleted ones', () {
    SharedLayers.deleted.add(8);
    expect(SharedLayers.adopt({'7': 'Cues', '8': 'Old', '0': 'X'}), isTrue);
    expect([for (final l in SharedLayers.all) l.name], ['Cues', 'Performance']);
    expect(SharedLayers.adopt({'7': 'Cues'}), isFalse);
  });
}
