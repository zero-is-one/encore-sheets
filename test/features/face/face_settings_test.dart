import 'package:encore_sheets/features/face/face_gesture.dart';
import 'package:encore_sheets/features/face/face_settings.dart';
import 'package:encore_sheets/features/reader/settings/app_prefs.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('starts off, with no actions and the default options', () {
    final s = FaceSettings();
    expect(s.on, isFalse);
    expect(s.anyAction, isFalse);
    expect(s[FaceGesture.smile].size, 3);
    expect(s[FaceGesture.smile].hold, 0.25);
    expect(s.quality, FaceCameraQuality.medium);
    expect(s.frameGap, 80);
    expect(s.processing, FaceProcessing.automatic);
    expect(s.externalCamera, isFalse);
  });

  test('every option survives saving and loading', () {
    final s = FaceSettings()
      ..on = true
      ..quality = FaceCameraQuality.high
      ..frameGap = 120
      ..processing = FaceProcessing.cpu
      ..externalCamera = true;
    s[FaceGesture.winkLeft]
      ..action = ReaderAction.previous
      ..size = 5
      ..hold = 0.4;
    s[FaceGesture.tiltUp].action = ReaderAction.faceGestures;
    final back = FaceSettings()..fromJson(s.toJson());
    expect(back.toJson(), s.toJson());
    expect(back.actionCount, 2);
    expect(back[FaceGesture.winkLeft].action, ReaderAction.previous);
  });

  test('out-of-range or unknown values fall back', () {
    final s = FaceSettings()
      ..fromJson({
        'gestures': {
          'smile': {'action': 'gone', 'size': 9, 'hold': 4.0},
        },
        'frameGap': 900,
        'quality': 'huge',
      });
    expect(s[FaceGesture.smile].action, isNull);
    expect(s[FaceGesture.smile].size, 6);
    expect(s[FaceGesture.smile].hold, 1.0);
    expect(s.frameGap, FaceSettings.maxFrameGap);
    expect(s.quality, FaceCameraQuality.medium);
  });
}
