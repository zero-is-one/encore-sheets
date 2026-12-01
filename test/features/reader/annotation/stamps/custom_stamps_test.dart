import 'dart:ui';

import 'package:encore_sheets/features/reader/annotation/ink/ink_model.dart';
import 'package:encore_sheets/features/reader/annotation/stamps/stamps.dart';
import 'package:flutter_test/flutter_test.dart';

InkItem _stroke(List<Offset> points, {int layer = 2}) => InkItem(
  kind: InkKind.pen,
  layer: layer,
  color: const Color(0xFF111111),
  width: 2,
  points: points,
);

void main() {
  final stamps = CustomStamps.shared;
  setUp(() => stamps.fromJson(const {}));

  test('a saved stamp is centred on (0, 0) and placed centred on a tap', () {
    final s = stamps.add('Bow', [
      _stroke(const [Offset(0.2, 0.3), Offset(0.3, 0.3)]),
      _stroke(const [Offset(0.25, 0.4)]),
    ]);
    expect(s.id, startsWith(minePrefix));
    expect(s.bounds.center.dx, closeTo(0, 1e-9));
    expect(s.bounds.center.dy, closeTo(0, 1e-9));

    const red = Color(0xFFDC2626);
    final placed = stampInk(s.id, const Offset(0.6, 0.5), red, 7);
    expect(placed, hasLength(2));
    expect(inkBounds(placed).center.dx, closeTo(0.6, 1e-9));
    expect(inkBounds(placed).center.dy, closeTo(0.5, 1e-9));
    expect(placed.every((i) => i.color == red && i.layer == 7), isTrue);
  });

  test('saved stamps can be found, renamed, removed, and reloaded', () {
    final a = stamps.add('My fermata', [
      _stroke(const [Offset(0.1, 0.1), Offset(0.2, 0.1)]),
    ]);
    final b = stamps.add('Breathe', [
      _stroke(const [Offset(0.5, 0.5), Offset(0.5, 0.6)]),
    ]);
    expect(searchStamps('ferm').first.id, a.id);
    expect(stampById(b.id)?.id, b.id);

    stamps.rename(a.id, 'Long hold');
    expect(stampLabel(stampById(a.id)!), 'Long hold');

    final json = stamps.toJson();
    stamps
      ..remove(b.id)
      ..fromJson(json);
    expect([for (final s in stamps.items) s.name], ['Long hold', 'Breathe']);

    stamps.remove(b.id);
    expect(stampById(b.id), isNull);
    expect(stampInk(b.id, Offset.zero, const Color(0xFF000000), 0), isEmpty);
    // Ids aren't reused after a delete.
    expect(
      stamps.add('Next', [
        _stroke(const [Offset.zero]),
      ]).id,
      isNot(b.id),
    );
  });

  test('a built-in stamp places one item at the stamp size', () {
    StampPrefs.shared.setSize(40);
    final placed = stampInk(
      'smufl:coda',
      const Offset(0.5, 0.5),
      const Color(0xFF000000),
      1,
    );
    expect(placed.single.text, 'smufl:coda');
    expect(placed.single.width, 40);
  });
}
