import 'dart:io';

import 'package:encore_sheets/core/storage/app_storage.dart';
import 'package:encore_sheets/features/reader/practice/practice_tools.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late Directory dir;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('practice_store_test');
    await AppStorage.init(dir: dir);
  });

  tearDown(() async {
    AppStorage.reset();
    await dir.delete(recursive: true);
  });

  test('metronome and tuner settings are kept with the score', () async {
    final a = PracticeTools(scoreId: 7, key: 'F major');
    expect(a.toneName, 'F4');
    a.metronome
      ..setBpm(66)
      ..setBeatsPerBar(3);
    a
      ..setReferencePitch(443)
      ..setToneNote(9);
    await AppStorage.flush();
    a.dispose();

    final b = PracticeTools(scoreId: 7, key: 'F major');
    addTearDown(b.dispose);
    expect(b.metronome.bpm, 66);
    expect(b.metronome.beatsPerBar, 3);
    expect(b.referencePitch, 443);
    // The saved tone wins over the key's tonic.
    expect(b.toneName, 'A4');

    // Another score keeps its own.
    final c = PracticeTools(scoreId: 8);
    addTearDown(c.dispose);
    expect(c.metronome.bpm, 120);
  });
}
