import 'dart:math' as math;

import 'package:encore_sheets/features/face/face_gesture.dart';
import 'package:encore_sheets/features/face/face_gestures.dart';
import 'package:encore_sheets/features/face/face_settings.dart';
import 'package:flutter_test/flutter_test.dart';

/// A face at rest, looking straight at the camera.
const _rest = FaceMeasurement(
  yaw: 0,
  pitch: 0,
  smile: 0,
  blinkLeft: 0,
  blinkRight: 0,
  browsUp: 0,
  jawOpen: 0,
  mouthLeft: 0,
  mouthRight: 0,
);

FaceMeasurement _face({
  double yaw = 0,
  double pitch = 0,
  double smile = 0,
  double blinkLeft = 0,
  double blinkRight = 0,
  double browsUp = 0,
  double jawOpen = 0,
  double mouthLeft = 0,
  double mouthRight = 0,
  int turns = 0,
}) => FaceMeasurement(
  yaw: yaw,
  pitch: pitch,
  smile: smile,
  blinkLeft: blinkLeft,
  blinkRight: blinkRight,
  browsUp: browsUp,
  jawOpen: jawOpen,
  mouthLeft: mouthLeft,
  mouthRight: mouthRight,
  turns: turns,
);

Duration _ms(int ms) => Duration(milliseconds: ms);

/// Feeds [d] the resting face for the learning time, from [start] ms, and
/// returns the next free time.
int _learn(FaceGestureDecider d, FaceSettings s, {int start = 0}) {
  for (var t = start; t <= start + 600; t += 100) {
    expect(d.feed(_rest, _ms(t), s), isEmpty);
  }
  return start + 700;
}

/// Holds [m] from [from] to [to] ms in 50 ms frames; every gesture fired.
List<FaceGesture> _hold(
  FaceGestureDecider d,
  FaceSettings s,
  FaceMeasurement m,
  int from,
  int to,
) => [for (var t = from; t <= to; t += 50) ...d.feed(m, _ms(t), s)];

void main() {
  late FaceSettings settings;
  late FaceGestureDecider d;

  setUp(() {
    settings = FaceSettings();
    d = FaceGestureDecider();
  });

  group('gestureStrength', () {
    test('head turns are the user’s own left and right', () {
      final left = _face(yaw: 20);
      expect(gestureStrength(FaceGesture.turnLeft, left), closeTo(0.5, 1e-9));
      expect(gestureStrength(FaceGesture.turnRight, left), 0);
      expect(gestureStrength(FaceGesture.turnRight, _face(yaw: -80)), 1);
    });

    test('measures the head from its resting position', () {
      final m = _face(yaw: 25, pitch: -10);
      expect(gestureStrength(FaceGesture.turnLeft, m, centerYaw: 25), 0);
      expect(
        gestureStrength(FaceGesture.tiltDown, m, centerPitch: 5),
        closeTo(0.5, 1e-9),
      );
    });

    test('a blink is not a wink', () {
      expect(
        gestureStrength(FaceGesture.winkLeft, _face(blinkLeft: 0.9)),
        greaterThan(0.9),
      );
      final blink = _face(blinkLeft: 0.9, blinkRight: 0.9);
      expect(gestureStrength(FaceGesture.winkLeft, blink), 0);
      expect(gestureStrength(FaceGesture.winkRight, blink), 0);
    });

    test('no face, no strength', () {
      for (final g in FaceGesture.values) {
        expect(gestureStrength(g, FaceMeasurement.none), isNull);
      }
    });
  });

  test('size 6 needs a clearly bigger gesture than size 1', () {
    expect(thresholdFor(1), closeTo(0.2, 1e-9));
    expect(thresholdFor(6), closeTo(0.85, 1e-9));
    for (var n = 2; n <= 6; n++) {
      expect(thresholdFor(n), greaterThan(thresholdFor(n - 1)));
    }
  });

  group('FaceGestureDecider', () {
    test('fires once, only after the hold time', () {
      var t = _learn(d, settings);
      final turned = _face(yaw: -30);
      // Held for 0.20 s of the 0.25 s: nothing.
      expect(_hold(d, settings, turned, t, t + 200), isEmpty);
      expect(d.feed(turned, _ms(t + 250), settings), [FaceGesture.turnRight]);
      // Still turned: it doesn't fire again.
      t += 300;
      expect(_hold(d, settings, turned, t, t + 1000), isEmpty);
    });

    test('stopping before the hold time does nothing', () {
      var t = _learn(d, settings);
      expect(_hold(d, settings, _face(smile: 0.9), t, t + 150), isEmpty);
      t += 200;
      expect(_hold(d, settings, _rest, t, t + 400), isEmpty);
    });

    test('fires again only after returning to rest', () {
      var t = _learn(d, settings);
      final open = _face(jawOpen: 0.8);
      expect(_hold(d, settings, open, t, t + 300), [FaceGesture.openMouth]);
      t += 350;
      // Halfway closed is not rest.
      expect(_hold(d, settings, _face(jawOpen: 0.4), t, t + 300), isEmpty);
      t += 350;
      expect(_hold(d, settings, open, t, t + 300), isEmpty);
      t += 350;
      expect(_hold(d, settings, _rest, t, t + 100), isEmpty);
      t += 150;
      expect(_hold(d, settings, open, t, t + 300), [FaceGesture.openMouth]);
    });

    test('a gesture made when the camera starts does not count', () {
      final smiling = _face(smile: 0.9);
      expect(_hold(d, settings, smiling, 0, 2000), isEmpty);
      expect(_hold(d, settings, _rest, 2050, 2200), isEmpty);
      expect(_hold(d, settings, smiling, 2250, 2600), [FaceGesture.smile]);
    });

    test('the hold time and size are each gesture’s own', () {
      settings
        ..[FaceGesture.raiseBrows].hold = 0.6
        ..[FaceGesture.raiseBrows].size = 6;
      var t = _learn(d, settings);
      // Big enough for size 3, not for size 6.
      expect(_hold(d, settings, _face(browsUp: 0.5), t, t + 1000), isEmpty);
      t += 1050;
      expect(_hold(d, settings, _rest, t, t + 100), isEmpty);
      t += 150;
      final big = _face(browsUp: 0.8);
      expect(_hold(d, settings, big, t, t + 550), isEmpty);
      expect(d.feed(big, _ms(t + 600), settings), [FaceGesture.raiseBrows]);
    });

    test('turning the head does not fire expressions', () {
      final t = _learn(d, settings);
      // Turned well past the quiet zone while smiling and winking.
      final turned = _face(yaw: 30, smile: 0.9, blinkLeft: 0.9);
      expect(_hold(d, settings, turned, t, t + 800), [FaceGesture.turnLeft]);
    });

    test('a blink fires neither wink', () {
      final t = _learn(d, settings);
      final blink = _face(blinkLeft: 0.95, blinkRight: 0.95);
      expect(_hold(d, settings, blink, t, t + 800), isEmpty);
    });

    test('learns the resting head, even turned a little', () {
      for (var t = 0; t <= 600; t += 100) {
        d.feed(_face(yaw: 15, pitch: -8), _ms(t), settings);
      }
      expect(d.centered, isTrue);
      // The usual slightly-turned head counts as rest.
      expect(_hold(d, settings, _face(yaw: 15, pitch: -8), 700, 1500), isEmpty);
      // A turn measured from there fires.
      expect(_hold(d, settings, _face(yaw: 45, pitch: -8), 1550, 1900), [
        FaceGesture.turnLeft,
      ]);
    });

    test('a head held somewhere else for a while rests there', () {
      final t = _learn(d, settings);
      final moved = _face(yaw: 14);
      expect(_hold(d, settings, moved, t, t + 3500), isEmpty);
      expect(
        _hold(d, settings, _face(yaw: 14, smile: 0.9), t + 3550, t + 4000),
        [FaceGesture.smile],
      );
    });

    test('looking away and back is no opposite turn', () {
      final t = _learn(d, settings);
      expect(_hold(d, settings, _face(yaw: 35), t, t + 5000), [
        FaceGesture.turnLeft,
      ]);
      expect(_hold(d, settings, _rest, t + 5050, t + 6000), isEmpty);
      // At rest again: a turn counts as ever.
      expect(_hold(d, settings, _face(yaw: 35), t + 6050, t + 6500), [
        FaceGesture.turnLeft,
      ]);
    });

    test('learns the resting head again after a rotation', () {
      final t = _learn(d, settings);
      expect(d.centered, isTrue);
      d.feed(_face(turns: 1), _ms(t), settings);
      expect(d.centered, isFalse);
      _learn(d, settings, start: t + 50);
      expect(d.centered, isTrue);
    });
  });

  test('headAngles reads yaw and pitch from the matrix', () {
    // A face turned 30° to the user’s left: rotation about the y axis.
    const a = 30 * math.pi / 180;
    final m = <double>[
      math.cos(a), 0, -math.sin(a), 0, //
      0, 1, 0, 0,
      math.sin(a), 0, math.cos(a), 0,
      0, 0, 0, 1,
    ];
    final h = headAngles(m);
    expect(h.yaw, closeTo(30, 1e-6));
    expect(h.pitch, closeTo(0, 1e-6));
  });
}
