import 'dart:io';
import 'dart:isolate';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui';

import 'package:encore_sheets/core/audio/audio_engine.dart';
import 'package:encore_sheets/core/audio/audio_owner.dart';
import 'package:encore_sheets/core/audio/file_player.dart';
import 'package:encore_sheets/core/audio/wav_file.dart';
import 'package:flutter/services.dart';
import 'package:flutter_soloud/flutter_soloud.dart';
import 'package:flutter_test/flutter_test.dart';

Duration ms(int n) => Duration(milliseconds: n);

/// [at], within a few blocks of sound and a slow moment of the machine.
Matcher about(int at, [int by = 120]) => isA<Duration>().having(
  (d) => (d.inMilliseconds - at).abs(),
  'ms off $at',
  lessThanOrEqualTo(by),
);

/// How high the tone in [wave] is, by how often it crosses zero upwards.
double pitchOf(Float32List wave, int rate) {
  var n = 0, first = 0, last = 0;
  for (var i = 1; i < wave.length; i++) {
    if (wave[i - 1] < 0 && wave[i] >= 0) {
      if (n++ == 0) first = i;
      last = i;
    }
  }
  return n < 2 ? 0 : (n - 1) * rate / (last - first);
}

/// Plays through the real engine, out loud on this machine, so only when
/// asked: `ENCORE_AUDIO=1 fvm flutter test test/core/audio`.
void main() {
  final asked = Platform.environment.containsKey('ENCORE_AUDIO');
  final binding = TestWidgetsFlutterBinding.ensureInitialized();
  late Directory dir;
  late String tone;

  setUpAll(() {
    AudioEngine.available = asked;
    dir = Directory.systemTemp.createTempSync('file-player');
    binding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (_) async => dir.path,
    );
    tone = '${dir.path}/tone.wav';
    writeWav(
      File(tone),
      channels: 1,
      rate: 44100,
      bits: 16,
      chunks: [
        Uint8List.sublistView(
          Int16List.fromList([
            for (var i = 0; i < 44100 * 6; i++)
              (8000 * math.sin(2 * math.pi * 440 * i / 44100)).round(),
          ]),
        ),
      ],
    );
  });

  tearDownAll(() async {
    if (asked) await AudioEngine.shared.release();
    AudioEngine.available = false;
    dir.deleteSync(recursive: true);
  });

  test('plays, slows down, jumps, pauses and ends', () async {
    final p = EngineFilePlayer();
    addTearDown(p.dispose);
    expect(await p.load(tone), ms(6000));
    p.seek(ms(1000));
    expect((p.position, p.playing), (ms(1000), false));
    p.play();
    await Future<void>.delayed(ms(1000));
    expect(p.position, about(2000));
    p.setSpeed(0.5);
    // By the clock: a busy machine can be late.
    final (from, clock) = (p.position.inMilliseconds, Stopwatch()..start());
    await Future<void>.delayed(ms(1000));
    expect(p.position, about(from + clock.elapsedMilliseconds ~/ 2));
    p.pause();
    final at = p.position;
    await Future<void>.delayed(ms(300));
    expect(p.position, about(at.inMilliseconds, 30));
    p
      ..setSpeed(1)
      ..seek(ms(5500))
      ..play();
    await p.changes.first.timeout(ms(3000));
    expect((p.completed, p.broken, p.position), (true, false, ms(6000)));
    // And again from the start.
    p
      ..seek(Duration.zero)
      ..play();
    await Future<void>.delayed(ms(500));
    expect(p.completed, isFalse);
    expect(p.position, about(500));
  }, skip: !asked);

  test('plays Ogg Vorbis', () async {
    final p = EngineFilePlayer();
    addTearDown(p.dispose);
    expect(await p.load('test/core/audio/tone.ogg'), about(1000, 30));
    p.play();
    await Future<void>.delayed(ms(500));
    expect(p.position, about(500));
    expect(p.playing, isTrue);
  }, skip: !asked);

  test(
    'a file gone from the disk breaks off, and plays once it is back',
    () async {
      final wav = File('${dir.path}/gone.wav');
      File(tone).copySync(wav.path);
      final p = EngineFilePlayer();
      addTearDown(p.dispose);
      await p.load(wav.path);
      wav.deleteSync();
      p
        ..seek(ms(500))
        ..play();
      await p.changes.first.timeout(ms(3000));
      expect(p.broken, isTrue);

      File(tone).copySync(wav.path);
      await p.load(wav.path);
      p
        ..seek(ms(500))
        ..play();
      await Future<void>.delayed(ms(700));
      expect(p.broken, isFalse);
      expect(p.position, about(1200, 250));
    },
    skip: !asked,
  );

  test('a converted file cleared from the cache is made again', () async {
    final p = EngineFilePlayer();
    addTearDown(p.dispose);
    await p.load('test/core/audio/tone.ogg');
    for (final f in dir.listSync()) {
      if (f.path.contains('encore_audio_')) f.deleteSync();
    }
    p
      ..seek(ms(200))
      ..play();
    await Future<void>.delayed(ms(500));
    expect(p.broken, isFalse);
    expect(p.position, greaterThan(ms(200)));
  }, skip: !asked);

  test(
    'many can be ready at once; one too many says it can not play',
    () async {
      final all = [for (var i = 0; i < 70; i++) EngineFilePlayer()];
      for (final p in all) {
        addTearDown(p.dispose);
        await p.load(tone);
      }
      for (final p in all.take(40)) {
        p.seek(ms(100));
      }
      all[39].play();
      await Future<void>.delayed(ms(400));
      expect(all[39].position, greaterThan(ms(100)));
      for (final p in all.skip(40)) {
        p.seek(ms(100));
      }
      final last = all.last;
      final told = last.changes.first;
      last.play();
      await told.timeout(ms(3000));
      expect(last.broken, isTrue);
    },
    skip: !asked,
  );

  test('the output rests once nothing plays', () async {
    final s = SoLoud.instance;
    final p = EngineFilePlayer();
    await p.load(tone);
    p.play();
    await Future<void>.delayed(ms(500));
    expect(s.getAudioDeviceState(), AudioDeviceState.started);
    p.pause();
    await Future<void>.delayed(ms(2000));
    expect(s.getAudioDeviceState(), AudioDeviceState.stopped);
    p.play();
    await Future<void>.delayed(ms(1000));
    expect(p.position, about(1500, 300));
    await p.dispose();
    await Future<void>.delayed(ms(2000));
    expect(s.getAudioDeviceState(), AudioDeviceState.stopped);
  }, skip: !asked);

  test('played again while the output is let go, it has it again', () async {
    final e = AudioEngine.shared;
    final p = EngineFilePlayer();
    addTearDown(p.dispose);
    await p.load(tone);
    p.play();
    await Future<void>.delayed(ms(300));
    final (note, gone) = ((await e.sine())!, p.changes.first);
    final old = e.play(note, volume: 0.1);
    final released = e.release();
    await gone;
    p.play();
    await released;
    await Future<void>.delayed(ms(800));
    expect(p.playing, isTrue);
    expect(IsolateNameServer.lookupPortByName(AudioOwner.portName), isNotNull);
    expect(e.elsewhere, isFalse);
    // A sound from before is not one of now.
    final at = p.position;
    e
      ..fadeOut(old, ms(10))
      ..stop(old);
    await Future<void>.delayed(ms(500));
    expect(p.broken, isFalse);
    expect(p.position, greaterThan(at + ms(200)));
  }, skip: !asked);

  test('closed while it loads, it takes the sound from nobody', () async {
    final e = AudioEngine.shared;
    await e.release();
    final other = AudioOwner(() async => fail('asked to let go'));
    await other.take();
    addTearDown(other.leave);
    final p = EngineFilePlayer();
    final loads = p.load(tone);
    await p.dispose();
    await loads;
    await Future<void>.delayed(ms(200));
    expect(e.elsewhere, isTrue);
  }, skip: !asked);

  test('several start and stay together', () async {
    final all = [for (var i = 0; i < 4; i++) EngineFilePlayer()];
    for (final p in all) {
      addTearDown(p.dispose);
      await p.load(tone);
      p
        ..setSpeed(0.75)
        ..setPitch(1.2);
    }
    for (final p in all) {
      p.seek(ms(500));
    }
    for (final p in all) {
      p.play();
    }
    await Future<void>.delayed(ms(2500));
    final at = [for (final p in all) p.position.inMilliseconds];
    expect(at.reduce(math.max) - at.reduce(math.min), lessThan(25));
    expect(at.first, greaterThan(1500));
  }, skip: !asked);

  test('the pitch changes by itself, and the speed does too', () async {
    final s = SoLoud.instance;
    final p = EngineFilePlayer();
    addTearDown(p.dispose);
    await p.load(tone);
    s.setVisualizationEnabled(true, windowSize: 4096);
    addTearDown(() => s.setVisualizationEnabled(false));
    Future<double> heard(double speed, double pitch) async {
      p
        ..setSpeed(speed)
        ..setPitch(pitch)
        ..seek(ms(200))
        ..play();
      await Future<void>.delayed(ms(700));
      final got = <double>[];
      final sub = s.audioVisualizationEvents.listen((e) {
        if (e.waveData case final w?) got.add(pitchOf(w, 44100));
      });
      await Future<void>.delayed(ms(800));
      await sub.cancel();
      p.pause();
      got.sort();
      return got[got.length ~/ 2];
    }

    expect(await heard(1, 1), closeTo(440, 12));
    expect(await heard(0.5, 1), closeTo(440, 12));
    expect(await heard(1, math.pow(2, 5 / 12).toDouble()), closeTo(587, 18));
    expect(await heard(0.5, 0.5), closeTo(220, 12));
    expect(await heard(1, 1), closeTo(440, 12));
  }, skip: !asked);

  test('another window takes the sound, and it can be had back', () async {
    final p = EngineFilePlayer();
    addTearDown(p.dispose);
    await p.load(tone);
    p.play();
    await Future<void>.delayed(ms(700));
    expect(p.position, about(700));
    final changed = p.changes.first;
    // The other window's: this one is asked to let go, as by its port.
    final other = ReceivePort();
    addTearDown(other.close);
    IsolateNameServer.lookupPortByName(AudioOwner.portName)!
        .send(other.sendPort);
    await changed;
    expect(p.playing, isFalse);
    expect(p.position, about(700, 250));
    final at = p.position.inMilliseconds;
    p.play();
    await Future<void>.delayed(ms(1000));
    expect(p.playing, isTrue);
    expect(p.position.inMilliseconds, inInclusiveRange(at + 400, at + 1100));
  }, skip: !asked);
}
