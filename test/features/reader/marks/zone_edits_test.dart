import 'dart:ui';

import 'package:encore_sheets/features/reader/marks/zone_edits.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const a = Rect.fromLTRB(0.1, 0.1, 0.9, 0.3);
  const b = Rect.fromLTRB(0.1, 0.5, 0.9, 0.7);

  test('split cuts a zone in two at a height', () {
    final z = splitZone([a, b], 0, 0.2)!;
    expect(z, [
      const Rect.fromLTRB(0.1, 0.1, 0.9, 0.2),
      const Rect.fromLTRB(0.1, 0.2, 0.9, 0.3),
      b,
    ]);
    expect(splitZone([a], 0, 0.105), isNull);
    expect(splitZone([a], 0, 0.5), isNull);
  });

  test('resize moves the named edges and keeps the zone on the page', () {
    final wider = resizeZone(a, (x: 1, y: 0), const Offset(0.05, 0.3));
    expect(wider.right, closeTo(0.95, 1e-9));
    expect([wider.left, wider.top, wider.bottom], [0.1, 0.1, 0.3]);
    final r = resizeZone(a, (x: -1, y: -1), const Offset(-0.5, -0.5));
    expect(r.left, 0);
    expect(r.top, 0);
    expect(r.bottom, 0.3);
    final squashed = resizeZone(a, (x: 0, y: 1), const Offset(0, -1));
    expect(squashed.height, closeTo(minZone, 1e-9));
  });

  test('a new zone goes in the tallest empty band, as wide as the rest', () {
    final z = newZone([a, b])!;
    // Bands: 0–0.1, 0.3–0.5, 0.7–1. The last is tallest.
    expect(z.left, 0.1);
    expect(z.right, 0.9);
    expect(z.top, closeTo(0.775, 1e-9));
    expect(z.bottom, closeTo(0.925, 1e-9));
    expect(newZone([])!.width, closeTo(0.9, 1e-9));
    expect(newZone([const Rect.fromLTRB(0, 0, 1, 1)]), isNull);
  });

  test('zones sort into reading order', () {
    const right = Rect.fromLTRB(0.5, 0.105, 0.9, 0.3);
    const left = Rect.fromLTRB(0.1, 0.1, 0.45, 0.3);
    expect(sortZones([b, right, left]), [left, right, b]);
  });
}
