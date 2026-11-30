import 'dart:math';

import 'package:encore_sheets/features/face/face_gestures.dart';
import 'package:encore_sheets/features/reader/settings/app_prefs.dart';
import 'package:flutter_test/flutter_test.dart';

const _neutral = FaceMeasurement(
  yaw: 0,
  leftEyeOpen: 0.95,
  rightEyeOpen: 0.95,
  mouthOpen: 0.02,
);

Duration _ms(int ms) => Duration(milliseconds: ms);

void main() {
  group('gestureStrength', () {
    test('head turned right is positive, left negative', () {
      expect(
        gestureStrength(FaceMode.head, const FaceMeasurement(yaw: -20)),
        0.5,
      );
      expect(
        gestureStrength(FaceMode.head, const FaceMeasurement(yaw: 80)),
        -1,
      );
    });

    test('a right wink is positive, a blink cancels out', () {
      const wink = FaceMeasurement(leftEyeOpen: 0.9, rightEyeOpen: 0.1);
      expect(gestureStrength(FaceMode.wink, wink), closeTo(0.8, 1e-9));
      const blink = FaceMeasurement(leftEyeOpen: 0.05, rightEyeOpen: 0.05);
      expect(gestureStrength(FaceMode.wink, blink), 0);
    });

    test('mouth is never negative; no face is null', () {
      expect(
        gestureStrength(FaceMode.mouth, const FaceMeasurement(mouthOpen: 0.3)),
        0.5,
      );
      expect(gestureStrength(FaceMode.mouth, FaceMeasurement.none), isNull);
      expect(FaceMeasurement.none.hasFace, isFalse);
    });
  });

  test('mouthOpenRatio: lip gap over mouth width', () {
    final upper = [const Point(0, 10), const Point(5, 10), const Point(10, 10)];
    final closed = [
      const Point(0, 10),
      const Point(5, 10),
      const Point(10, 10),
    ];
    final open = [const Point(0, 10), const Point(5, 16), const Point(10, 10)];
    expect(mouthOpenRatio(upper, closed), 0);
    expect(mouthOpenRatio(upper, open), closeTo(0.6, 1e-9));
    expect(mouthOpenRatio([const Point(0, 0)], open), isNull);
  });

  group('FaceGestureDecider', () {
    FaceStep? feed(
      FaceGestureDecider d,
      FaceMeasurement m,
      int ms, {
      FaceMode mode = FaceMode.head,
      double threshold = 0.5,
      bool reverse = false,
    }) =>
        d.feed(m, _ms(ms), mode: mode, threshold: threshold, reverse: reverse);

    test('one step per head turn, back to neutral before the next', () {
      final d = FaceGestureDecider();
      expect(feed(d, _neutral, 0), isNull);
      expect(feed(d, const FaceMeasurement(yaw: -30), 100), FaceStep.next);
      // Still turned: no repeat, even long after.
      expect(feed(d, const FaceMeasurement(yaw: -35), 2000), isNull);
      expect(feed(d, _neutral, 2100), isNull);
      expect(feed(d, const FaceMeasurement(yaw: 30), 2200), FaceStep.previous);
    });

    test('at least 700 ms between steps', () {
      final d = FaceGestureDecider();
      expect(feed(d, const FaceMeasurement(yaw: -30), 0), FaceStep.next);
      expect(feed(d, _neutral, 200), isNull);
      expect(feed(d, const FaceMeasurement(yaw: -30), 400), isNull);
      // Still armed (it never returned to neutral since), so it fires once
      // the gap has passed.
      expect(feed(d, const FaceMeasurement(yaw: -30), 800), FaceStep.next);
    });

    test('threshold sets how far to turn', () {
      final d = FaceGestureDecider();
      // 12° is 0.3 of a full turn: enough when sensitive, not when deliberate.
      expect(feed(d, const FaceMeasurement(yaw: -12), 0, threshold: 1), isNull);
      expect(
        feed(d, const FaceMeasurement(yaw: -12), 10, threshold: 0),
        FaceStep.next,
      );
    });

    test('reverse swaps directions', () {
      final d = FaceGestureDecider();
      expect(
        feed(d, const FaceMeasurement(yaw: -30), 0, reverse: true),
        FaceStep.previous,
      );
    });

    test('winks: right eye next, left eye previous', () {
      final d = FaceGestureDecider();
      const right = FaceMeasurement(leftEyeOpen: 0.95, rightEyeOpen: 0.05);
      const left = FaceMeasurement(leftEyeOpen: 0.05, rightEyeOpen: 0.95);
      expect(feed(d, right, 0, mode: FaceMode.wink), FaceStep.next);
      expect(feed(d, _neutral, 300, mode: FaceMode.wink), isNull);
      expect(feed(d, left, 900, mode: FaceMode.wink), FaceStep.previous);
    });

    test('open mouth only goes forward, even reversed', () {
      final d = FaceGestureDecider();
      const open = FaceMeasurement(mouthOpen: 0.5);
      expect(
        feed(d, open, 0, mode: FaceMode.mouth, reverse: true),
        FaceStep.next,
      );
    });

    test('losing the face neither steps nor re-arms', () {
      final d = FaceGestureDecider();
      expect(feed(d, const FaceMeasurement(yaw: -30), 0), FaceStep.next);
      expect(feed(d, FaceMeasurement.none, 1000), isNull);
      expect(d.strength, isNull);
      expect(feed(d, const FaceMeasurement(yaw: -30), 2000), isNull);
    });
  });
}
