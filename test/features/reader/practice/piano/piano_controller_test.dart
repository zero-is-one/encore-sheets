import 'dart:io';

import 'package:encore_sheets/core/storage/app_storage.dart';
import 'package:encore_sheets/features/reader/practice/audio/piano_voices.dart';
import 'package:encore_sheets/features/reader/practice/piano/piano_controller.dart';
import 'package:encore_sheets/features/reader/practice/tuning.dart';
import 'package:flutter_test/flutter_test.dart';

/// Notes started and stopped, instead of sound.
class FakeVoices extends PianoVoices {
  final log = <String>[];

  /// Each [prepare] call's notes.
  final prepared = <List<int>>[];

  @override
  void prepare(Iterable<int> midis) => prepared.add(midis.toList());

  @override
  void play(int midi, {required int a4}) => log.add('play $midi @$a4');

  @override
  void stop(int midi) => log.add('stop $midi');

  @override
  void stopAll({Set<int> keep = const {}}) =>
      log.add('stopAll ${keep.toList()..sort()}');
}

void main() {
  late Directory dir;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('piano_test');
    await AppStorage.init(dir: dir);
  });

  tearDown(() async {
    await AppStorage.flush();
    AppStorage.reset();
    await dir.delete(recursive: true);
  });

  test('starts closed, on C3, labelled, at 440 Hz, pedal up', () {
    final p = PianoController(voices: FakeVoices());
    expect(p.open, isFalse);
    expect(p.first, 16);
    expect(p.labels, isTrue);
    expect(p.a4, 440);
    expect(p.pedal, isFalse);
  });

  test('remembers its set-up between uses', () {
    PianoController(voices: FakeVoices())
      ..setHeight(240, max: 400)
      ..setFirst(30)
      ..zoom(2)
      ..setLabels(false)
      ..togglePedal()
      ..show();
    final again = PianoController(voices: FakeVoices())..load();
    expect(again.height, 240);
    expect(again.first, 30);
    expect(again.keyWidth, 72);
    expect(again.labels, isFalse);
    expect(again.pedal, isTrue);
    expect(again.open, isFalse);
  });

  test('keeps settings in range', () {
    final p = PianoController(voices: FakeVoices())
      ..setHeight(20, max: 400)
      ..setA4(500)
      ..zoom(-20)
      ..setFirst(-4);
    expect(p.height, PianoController.minHeight);
    expect(p.a4, PianoController.maxA4);
    expect(p.keyWidth, PianoController.minKeyWidth);
    expect(p.first, 0);
    p
      ..setHeight(900, max: 300)
      ..setA4(100)
      ..zoom(20);
    expect(p.height, 300);
    expect(p.a4, PianoController.minA4);
    expect(p.keyWidth, PianoController.maxKeyWidth);
  });

  test('its old tuning becomes the one new scores start on', () {
    AppStorage.write('piano', {'a4': 442});
    PianoController(voices: FakeVoices())
      ..load()
      // Saving its set-up drops the old tuning from piano.json.
      ..setLabels(false);
    expect(AppStorage.read('piano')!.containsKey('a4'), isFalse);
    expect(Tuning.last, 442);
    // One set since wins.
    Tuning.setLast(445);
    PianoController(voices: FakeVoices()).load();
    expect(Tuning.last, 445);
  });

  test('ignores a damaged save', () {
    AppStorage.write('piano', {'height': 'tall', 'labels': 3});
    final p = PianoController(voices: FakeVoices())..load();
    expect(p.height, 180);
    expect(p.labels, isTrue);
  });

  test('keys play in tune and stop when let go', () {
    final v = FakeVoices();
    final p = PianoController(voices: v)
      ..setA4(442)
      ..noteOn(60);
    expect(p.held, {60});
    p.noteOff(60);
    expect(p.held, isEmpty);
    expect(v.log, ['play 60 @442', 'stop 60']);
  });

  test('the pedal lets keys ring, and releasing it stops them', () {
    final v = FakeVoices();
    final p = PianoController(voices: v)
      ..togglePedal()
      ..noteOn(60)
      ..noteOff(60)
      ..noteOn(64);
    expect(v.log, ['play 60 @440', 'play 64 @440']);
    p.togglePedal();
    // Notes still held keep sounding.
    expect(v.log.last, 'stopAll [64]');
  });

  test('closing stops everything', () {
    final v = FakeVoices();
    final p = PianoController(voices: v)
      ..show()
      ..noteOn(60)
      ..close();
    expect(p.open, isFalse);
    expect(p.held, isEmpty);
    expect(v.log.last, 'stopAll []');
  });
}
