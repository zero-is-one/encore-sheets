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

  test('a metronome and tuner put back to how they start out are so in the '
      'score open on the other device too', () async {
    await d.on('a');
    await d.import();
    await open((t) async {
      t.metronome.setBpm(135);
      t.setToneNote(2);
    });
    await d.sync();
    await d.on('b');
    await d.sync();
    await d.on('a');
    await open((t) async {
      t.metronome.setBpm(120);
      t.setToneNote(9);
    });
    await d.sync();
    await d.on('b');
    Tuning.setLast(415);
    await open((t) async {
      expect((t.metronome.bpm, t.toneNote), (135, 2));
      await d.sync();
      void check() => expect(
        (t.metronome.bpm, t.toneNote, t.referencePitch),
        (120, 9, 440),
      );
      check();
      // The next save doesn't bring the old ones back.
      t.metronome.setBeatsPerBar(3);
      await d.sync();
      check();
    });
    await d.on('a');
    await d.sync();
    await open((t) async {
      expect((t.metronome.bpm, t.metronome.beatsPerBar), (120, 3));
      expect(t.toneNote, 9);
    });
  });

  test('a score open with no tuning of its own keeps the one it started on '
      'as others change it', () async {
    await d.on('a');
    await d.import();
    await d.sync();
    await d.on('b');
    await d.sync();
    await d.on('a');
    await open((t) async => t.metronome.setBpm(90));
    await d.sync();
    await d.on('b');
    Tuning.setLast(442);
    await open((t) async {
      await d.sync();
      expect((t.metronome.bpm, t.referencePitch), (90, 442));
    });
  });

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
