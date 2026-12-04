import 'dart:ui';

import 'package:encore_sheets/features/reader/score_view/page_turn_math.dart';
import 'package:encore_sheets/features/reader/score_view/reflow_layout.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const zones = <ReflowZone>[
    (page: 0, rect: Rect.fromLTWH(0.1, 0.1, 0.8, 0.1)),
    (page: 0, rect: Rect.fromLTWH(0.1, 0.3, 0.5, 0.2)),
    (page: 1, rect: Rect.fromLTWH(0, 0.1, 1, 0.1)),
  ];

  ReflowLayout lay(double zoom, {double shortSide = 1000}) => layoutReflow(
    zones: zones,
    zoom: zoom,
    shortSide: shortSide,
    aspectOf: (_) => 1,
    zoneGap: 20,
    pageGap: 50,
  );

  group('layoutReflow', () {
    test('lays zones end to end with gaps, larger between pages', () {
      final l = lay(1);
      expect(l.lefts, [0, 820, 1370]);
      expect(l.sizes[1], const Size(500, 200));
      expect(l.width, 1370 + 1000);
      expect(l.band, 200);
    });

    test('the zoom scales every zone', () {
      final one = lay(1);
      final two = lay(2);
      for (var i = 0; i < zones.length; i++) {
        expect(two.sizes[i].width, one.sizes[i].width * 2);
        expect(two.sizes[i].height, one.sizes[i].height * 2);
      }
      expect(two.band, one.band * 2);
    });

    test('a page shows zoom times the shorter side wide', () {
      expect(lay(2, shortSide: 800).sizes[0].width, 0.8 * 2 * 800);
    });

    test('finds the zone at an offset, and the page starts', () {
      final l = lay(1);
      expect(l.indexAt(-5), 0);
      expect(l.indexAt(819), 0);
      expect(l.indexAt(820), 1);
      expect(l.indexAt(5000), 2);
      expect(l.xOfPage(1), 1370);
      expect(l.xOfPage(7), 1370);
    });

    test('an anchor keeps its place in the music across zooms', () {
      final a = lay(1).anchorAt(820 + 275);
      expect(a.index, 1);
      expect(a.t, closeTo(0.5, 1e-9));
      final two = lay(2);
      expect(two.xOf(a), two.lefts[1] + two.extents[1] / 2);
    });

    test('no zones lays out nothing', () {
      final l = layoutReflow(
        zones: const [],
        zoom: 2,
        shortSide: 800,
        aspectOf: (_) => 1,
      );
      expect(l.isEmpty, isTrue);
      expect(l.width, 0);
      expect(l.xOfPage(3), 0);
    });
  });

  group('reflowTurnTarget', () {
    test('moves half a screen either way', () {
      expect(
        reflowTurnTarget(offset: 100, viewport: 800, max: 5000, dir: 1),
        500,
      );
      expect(
        reflowTurnTarget(offset: 900, viewport: 800, max: 5000, dir: -1),
        500,
      );
    });

    test('stops at the ends, then goes past them', () {
      expect(
        reflowTurnTarget(offset: 4800, viewport: 800, max: 5000, dir: 1),
        5000,
      );
      expect(
        reflowTurnTarget(offset: 5000, viewport: 800, max: 5000, dir: 1),
        isNull,
      );
      expect(
        reflowTurnTarget(offset: 0, viewport: 800, max: 5000, dir: -1),
        isNull,
      );
    });
  });

  test('nextSpeed steps and clamps at both ends', () {
    expect(nextSpeed(4, 1), 5);
    expect(nextSpeed(4, -1), 3);
    expect(nextSpeed(0, -1), 0);
    expect(nextSpeed(reflowSpeeds.length - 1, 1), reflowSpeeds.length - 1);
  });
}
