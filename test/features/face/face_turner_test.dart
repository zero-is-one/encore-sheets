import 'package:encore_sheets/features/face/face_gestures.dart';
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
  late FaceTurns prefs;
  late FaceTurner turner;

  setUp(() {
    source = FakeFaceSource();
    prefs = FaceTurns();
    turner = FaceTurner(source: () => source, supported: true, prefs: prefs);
  });

  test('runs only while attached and on', () async {
    turner.attach();
    await _settle();
    expect(source.started, isFalse);
    await turner.enable();
    expect(source.started, isTrue);
    expect(turner.running, isTrue);
    turner.disable();
    await _settle();
    expect(source.started, isFalse);
    await turner.enable();
    turner.detach();
    await _settle();
    expect(source.started, isFalse);
    expect(source.starts, 2);
  });

  test('gestures become steps', () async {
    final steps = <FaceStep>[];
    turner.steps.listen(steps.add);
    turner.attach();
    await turner.enable();
    source
      ..send(const FaceMeasurement(yaw: 0))
      ..send(const FaceMeasurement(yaw: -35));
    await _settle();
    expect(steps, [FaceStep.next]);
    expect(turner.seesFace, isTrue);
    expect(turner.level, greaterThan(0.8));
    turner.detach();
  });

  test('refused camera access turns the switch back off', () async {
    source.failWith = FaceSourceError.denied;
    turner.attach();
    await turner.enable();
    await _settle();
    expect(prefs.on, isFalse);
    expect(turner.error, FaceSourceError.denied);
    expect(turner.running, isFalse);
    turner.detach();
  });

  test('stops in the background', () async {
    prefs.on = true;
    turner.attach();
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
    turner.detach();
  });

  test('unsupported platforms never open the camera', () async {
    final t = FaceTurner(source: () => source, supported: false, prefs: prefs)
      ..attach();
    await t.enable();
    expect(source.starts, 0);
    t.detach();
  });
}
