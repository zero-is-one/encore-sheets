import 'package:encore_sheets/features/face/face_gesture.dart';
import 'package:encore_sheets/features/face/face_gestures.dart';
import 'package:encore_sheets/features/face/face_settings.dart';
import 'package:encore_sheets/features/face/face_source.dart';
import 'package:encore_sheets/features/face/face_turner.dart';
import 'package:encore_sheets/features/reader/settings/app_prefs.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fake_face_source.dart';

Future<void> _settle() => Future<void>.delayed(Duration.zero);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakeFaceSource source;
  late FaceSettings settings;
  late FaceTurner turner;

  setUp(() {
    source = FakeFaceSource();
    settings = FaceSettings();
    turner = FaceTurner(
      source: () => source,
      supported: true,
      settings: settings,
    );
  });

  void giveAction() => settings.update(
    () => settings[FaceGesture.turnRight].action = ReaderAction.next,
  );

  group('the reader', () {
    test('never opens the camera with no actions set', () async {
      turner.attachReader();
      await turner.enable();
      expect(source.starts, 0);
      giveAction();
      await _settle();
      expect(source.started, isTrue);
      turner.detachReader();
      await _settle();
      expect(source.started, isFalse);
    });

    test('runs only while on', () async {
      giveAction();
      turner.attachReader();
      await _settle();
      expect(source.started, isFalse);
      await turner.enable();
      expect(turner.running, isTrue);
      turner.disable();
      await _settle();
      expect(source.started, isFalse);
      turner.detachReader();
    });

    test('stops while marking up', () async {
      giveAction();
      turner.attachReader();
      await turner.enable();
      turner.readerPaused = true;
      await _settle();
      expect(source.started, isFalse);
      turner.readerPaused = false;
      await _settle();
      expect(source.started, isTrue);
      turner.detachReader();
    });

    test('recognized gestures send their actions', () async {
      final actions = <ReaderAction>[];
      turner.actions.listen(actions.add);
      giveAction();
      turner.attachReader();
      await turner.enable();
      await _play(source, const FaceMeasurement(yaw: -30));
      await _settle();
      expect(actions, [ReaderAction.next]);
      expect(turner.recognized, FaceGesture.turnRight);
      turner.detachReader();
    });
  });

  group('the panel', () {
    test('runs the camera with no actions, and never runs one', () async {
      final actions = <ReaderAction>[];
      turner.actions.listen(actions.add);
      turner.attachPanel();
      await turner.enable();
      expect(source.started, isTrue);
      giveAction();
      final before = turner.recognizedCount;
      await _play(source, const FaceMeasurement(yaw: -30));
      await _settle();
      expect(turner.recognizedCount, before + 1);
      expect(turner.recognized, FaceGesture.turnRight);
      expect(actions, isEmpty);
      turner.detachPanel();
    });
  });

  test('refused camera access turns the switch back off', () async {
    source.failWith = FaceSourceError.denied;
    turner.attachPanel();
    await turner.enable();
    await _settle();
    expect(settings.on, isFalse);
    expect(turner.error, FaceSourceError.denied);
    expect(turner.running, isFalse);
    turner.detachPanel();
  });

  test('a failed start keeps the switch on', () async {
    source.failWith = FaceSourceError.failed;
    turner.attachPanel();
    await turner.enable();
    expect(settings.on, isTrue);
    expect(turner.error, FaceSourceError.failed);
    turner.detachPanel();
  });

  test('camera options take effect at once', () async {
    turner.attachPanel();
    await turner.enable();
    expect(source.starts, 1);
    settings.update(() => settings.frameGap = 150);
    await _settle();
    expect(source.gap, 150);
    expect(source.starts, 1);
    settings.update(() => settings.processing = FaceProcessing.cpu);
    await _settle();
    expect(source.starts, 2);
    expect(source.config!.processing, FaceProcessing.cpu);
    settings.update(() => settings.externalCamera = true);
    await _settle();
    expect(source.starts, 3);
    turner.detachPanel();
  });

  test('stops in the background', () async {
    settings.on = true;
    turner.attachPanel();
    await _settle();
    expect(source.started, isTrue);
    final binding = TestWidgetsFlutterBinding.instance;
    binding
      ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
      ..handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    await _settle();
    expect(source.started, isFalse);
    binding
      ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
      ..handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await _settle();
    expect(source.started, isTrue);
    turner.detachPanel();
  });

  test('unsupported platforms never open the camera', () async {
    final t = FaceTurner(
      source: () => source,
      supported: false,
      settings: settings,
    )..attachPanel();
    await t.enable();
    expect(source.starts, 0);
    t.detachPanel();
  });

  test('held off while something else uses the camera', () async {
    giveAction();
    turner.attachReader();
    await turner.enable();
    expect(source.started, isTrue);
    await turner.hold();
    expect(source.started, isFalse);
    turner.readerPaused = true;
    turner.readerPaused = false;
    await _settle();
    expect(source.started, isFalse);
    turner.release();
    await _settle();
    expect(source.started, isTrue);
    turner.detachReader();
  });

  test('a mirrored image swaps left and right', () {
    const m = FaceMeasurement(
      yaw: 12,
      pitch: 5,
      blinkLeft: 1,
      blinkRight: 0,
      mouthLeft: 0.25,
      mouthRight: 0.75,
      turns: 3,
    );
    final u = m.unmirrored;
    expect((u.yaw, u.pitch, u.turns), (-12, 5, 3));
    expect((u.blinkLeft, u.blinkRight), (0, 1));
    expect((u.mouthLeft, u.mouthRight), (0.75, 0.25));
    expect(FaceMeasurement.none.unmirrored.hasFace, isFalse);
  });
}

/// Rests long enough to learn the resting head, then holds [m] past the
/// default hold time (real time: the turner reads its own clock).
Future<void> _play(FakeFaceSource source, FaceMeasurement m) async {
  for (var i = 0; i < 7; i++) {
    source.send(const FaceMeasurement(yaw: 0, pitch: 0));
    await Future<void>.delayed(const Duration(milliseconds: 100));
  }
  for (var i = 0; i < 4; i++) {
    source.send(m);
    await Future<void>.delayed(const Duration(milliseconds: 100));
  }
}
