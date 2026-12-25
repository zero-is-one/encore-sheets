import 'package:encore_sheets/features/reader/practice/practice_tools.dart';
import 'package:encore_sheets/features/reader/practice/tuning.dart';
import 'package:flutter_test/flutter_test.dart';

import 'devices.dart';

/// Practice settings of a score changed on one device, arriving on another.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Devices d;
  setUp(() => d = Devices());
  tearDown(() => d.close());

  /// The score is open while [f] runs.
  Future<T> open<T>(Future<T> Function(PracticeTools t) f) async {
    final t = PracticeTools(scoreId: d.score.id);
    try {
      return await f(t);
    } finally {
      t.dispose();
    }
  }

  test('the standard tuning picked for a score is kept on a device with '
      'another', () async {
    await d.on('a');
    await d.import();
    await open((t) async => t.setReferencePitch(442));
    await d.sync();
    await d.on('b');
    await d.sync();
    Tuning.setLast(415);
    await open((t) async => expect(t.referencePitch, 442));
    await d.on('a');
    await open((t) async => t.setReferencePitch(440));
    await d.sync();
    await d.on('b');
    await d.sync();
    await open((t) async {
      expect(t.referencePitch, 440);
      // Saved here, it still is.
      t.metronome.setBpm(77);
    });
    await d.sync();
    await d.on('c');
    Tuning.setLast(415);
    await d.sync();
    await open((t) async => expect(t.referencePitch, 440));
  });
}
