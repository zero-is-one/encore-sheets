import 'package:encore_sheets/features/reader/practice/audio/piano_output.dart';
import 'package:encore_sheets/features/reader/practice/audio/piano_voices.dart';
import 'package:flutter_test/flutter_test.dart';

/// Voices started and faded, instead of sound. Notes in [ready] have
/// their samples.
class FakeOutput extends PianoOutput {
  final log = <String>[];
  final ready = <int>{};
  var _next = 0;

  @override
  void open() => log.add('open');

  @override
  void close() => log.add('close');

  @override
  void prepare(Iterable<int> midis) => log.add('prepare ${midis.toList()}');

  @override
  void prepareNow(int midi) => log.add('prepare now $midi');

  @override
  bool has(int midi) => ready.contains(midi);

  @override
  Object? start(int midi, {double speed = 1}) {
    final v = 'v${_next++}';
    log.add('start $midi x${speed.toStringAsFixed(3)} $v');
    return v;
  }

  @override
  void release(Object voice, Duration fade) =>
      log.add('release $voice ${fade.inMilliseconds}ms');

  @override
  void dispose() {}

  /// [midi]'s sample arrives.
  void arrive(int midi) {
    ready.add(midi);
    onReady?.call(midi);
  }
}

void main() {
  late FakeOutput out;
  late SampledVoices voices;
  late DateTime now;

  setUp(() {
    out = FakeOutput()..ready.addAll([60, 62, 64]);
    now = DateTime(2026);
    voices = SampledVoices(out)..clock = () => now;
  });

  test('a press starts a voice at once and a release fades it', () {
    voices
      ..play(60, a4: 440)
      ..stop(60);
    expect(out.log, ['start 60 x1.000 v0', 'release v0 180ms']);
  });

  test('a slide starts each key and fades the one left behind', () {
    voices
      ..play(60, a4: 440)
      ..stop(60)
      ..play(62, a4: 440)
      ..stop(62)
      ..play(64, a4: 440);
    expect(out.log.where((l) => l.startsWith('start')), hasLength(3));
  });

  test('chords play together, each with its own voice', () {
    voices
      ..play(60, a4: 440)
      ..play(64, a4: 440)
      ..stop(60);
    expect(out.log, [
      'start 60 x1.000 v0',
      'start 64 x1.000 v1',
      'release v0 180ms',
    ]);
  });

  test('striking a ringing key again starts it afresh', () {
    voices
      ..play(60, a4: 440)
      ..play(60, a4: 440);
    expect(out.log, [
      'start 60 x1.000 v0',
      'release v0 40ms',
      'start 60 x1.000 v1',
    ]);
  });

  test('tuning plays the samples faster or slower', () {
    voices.play(60, a4: 442);
    expect(out.log.single, startsWith('start 60 x1.005'));
  });

  test('a key pressed before its sample is ready starts when it arrives', () {
    voices.play(67, a4: 440);
    expect(out.log, ['prepare now 67']);
    now = now.add(const Duration(milliseconds: 100));
    out.arrive(67);
    expect(out.log.last, 'start 67 x1.000 v0');
  });

  test('…unless it was let go, or the sample came too late', () {
    voices
      ..play(67, a4: 440)
      ..stop(67)
      ..play(69, a4: 440);
    out.arrive(67);
    now = now.add(const Duration(milliseconds: 400));
    out.arrive(69);
    expect(out.log.where((l) => l.startsWith('start')), isEmpty);
  });

  test('stopAll keeps the keys still held', () {
    voices
      ..play(60, a4: 440)
      ..play(62, a4: 440)
      ..stopAll(keep: {62});
    expect(out.log.last, 'release v0 180ms');
    voices.stopAll();
    expect(out.log.last, 'release v1 180ms');
  });
}
