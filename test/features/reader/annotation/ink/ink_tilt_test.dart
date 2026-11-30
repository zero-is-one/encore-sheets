import 'dart:math' as math;

import 'package:encore_sheets/features/reader/annotation/ink/ink_json.dart';
import 'package:encore_sheets/features/reader/annotation/ink/ink_model.dart';
import 'package:encore_sheets/features/reader/annotation/ink/ink_tilt.dart';
import 'package:encore_sheets/features/reader/settings/app_prefs.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

InkItem _stroke({List<double> tilts = const []}) => InkItem(
  kind: InkKind.pen,
  layer: 0,
  color: const Color(0xFF111111),
  width: 2,
  points: const [Offset(0.1, 0.1), Offset(0.2, 0.2)],
  pressures: const [0.5, 0.6],
  tilts: tilts,
);

void main() {
  tearDown(() => StylusPrefs.shared.tilt = false);

  test('upright draws the normal line', () {
    expect(tiltWidthFactor(0), 1);
    expect(tiltOpacityFactor(0), 1);
    expect(tiltWidthFactor(tiltDeadZone), 1);
  });

  test('tilting over widens up to 3x and lightens', () {
    expect(tiltWidthFactor(1), closeTo(3, 1e-9));
    expect(tiltOpacityFactor(1), closeTo(tiltMinOpacity, 1e-9));
    const mid = (tiltDeadZone + 1) / 2;
    expect(tiltWidthFactor(mid), closeTo(2, 1e-9));
    expect(tiltWidthFactor(0.9), greaterThan(tiltWidthFactor(0.6)));
    expect(tiltOpacityFactor(0.9), lessThan(tiltOpacityFactor(0.6)));
  });

  test('JSON round trip keeps tilt when present', () {
    final back = <int, List<InkItem>>{};
    inkFromJson(
      back,
      inkToJson({
        0: [
          _stroke(tilts: const [0.2, 0.8]),
        ],
      }),
    );
    expect(back[0]!.single.tilts, [0.2, 0.8]);
    expect(back[0]!.single.pressures, [0.5, 0.6]);
  });

  test('JSON without tilt stays without it, and old files load', () {
    final json = inkToJson({
      0: [_stroke()],
    });
    final list = json['0']! as List;
    expect((list.single as Map).containsKey('a'), isFalse);
    final back = <int, List<InkItem>>{};
    inkFromJson(back, json);
    expect(back[0]!.single.tilts, isEmpty);
  });

  test('stylus tilt is read only from a stylus with the setting on', () {
    const flat = PointerDownEvent(
      kind: PointerDeviceKind.stylus,
      tilt: math.pi / 2,
    );
    expect(stylusTilt(flat), isNull);
    StylusPrefs.shared.tilt = true;
    expect(stylusTilt(flat), closeTo(1, 1e-9));
    expect(stylusTilt(const PointerDownEvent(tilt: math.pi / 4)), isNull);
  });
}
