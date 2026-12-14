import 'dart:io';

import 'package:encore_sheets/core/storage/app_storage.dart';
import 'package:encore_sheets/features/reader/practice/audio/piano_voices.dart';
import 'package:encore_sheets/features/reader/practice/piano/piano_controller.dart';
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

  test('a new score starts on the last tuning set', () async {
    final a = PracticeTools(scoreId: 11);
    expect(a.referencePitch, 440);
    a.setReferencePitch(442);
    final b = PracticeTools(scoreId: 12);
    expect(b.referencePitch, 442);
    // A score with its own keeps it.
    b.setReferencePitch(415);
    await AppStorage.flush();
    a.dispose();
    b.dispose();
    final again = PracticeTools(scoreId: 11);
    addTearDown(again.dispose);
    expect(again.referencePitch, 442);
  });

  test('the piano’s old tuning seeds new scores’', () {
    AppStorage.write('piano', {'a4': 443, 'labels': false});
    final a = PracticeTools(scoreId: 5);
    addTearDown(a.dispose);
    expect(a.referencePitch, 443);
  });

  test('the piano plays in the open score’s tuning', () {
    final t = PracticeTools(scoreId: 6);
    final piano = PianoController(voices: PianoVoices())..tuning = t;
    addTearDown(() {
      piano.tuning = null;
      t.dispose();
    });
    var changes = 0;
    piano.addListener(() => changes++);
    t.setReferencePitch(441);
    expect(piano.a4, 441);
    expect(changes, 1);
    // Setting it from the piano sets the score's.
    piano.setA4(444);
    expect(t.referencePitch, 444);
    // Other changes to the tools leave the piano alone.
    t.setToneOctave(5);
    expect(changes, 2);
  });

  test('audio settings are kept with the score', () async {
    final a = PracticeTools(scoreId: 3);
    a.track
      ..setSpeed(0.5)
      ..setPitch(-2)
      ..setCents(15)
      ..setVolume(0.6)
      ..setStayOnScore(true)
      ..setTurnPages(false)
      ..setLoopOn(false);
    await AppStorage.flush();
    a.dispose();

    final b = PracticeTools(scoreId: 3);
    addTearDown(b.dispose);
    final t = b.track;
    expect((t.speed, t.pitch, t.cents), (0.5, -2, 15));
    expect(t.volume, 0.6);
    expect(t.stayOnScore, isTrue);
    expect(t.turnPages, isFalse);
    expect(t.loopOn, isFalse);
  });

  test('a linked track from before the library joins it', () async {
    final f = AppStorage.file('audio/4/track.mp3')
      ..createSync(recursive: true)
      ..writeAsBytesSync([0]);
    AppStorage.write('practice/4', {
      'track': {
        'path': 'audio/4/track.mp3',
        'name': 'Accompaniment',
        'ms': 60000,
        'speed': 0.8,
        'pitch': 1,
        'cues': [
          {'page': 2, 'ms': 30000},
        ],
      },
    });
    final t = PracticeTools(scoreId: 4);
    addTearDown(t.dispose);
    final lib = AudioLibrary.shared;
    final item = lib.byFile('audio/4/track.mp3')!;
    expect(item.name, 'Accompaniment');
    expect(item.scores, {4});
    expect(t.audio.sources.single.libraryId, item.id);
    expect(t.track.speed, 0.8);
    expect(t.audio.cuesFor('lib:${item.id}').single.page, 2);
    expect(f.existsSync(), isTrue);

    // Saving writes it back as the score's track, the shape sync carries.
    t.track.setPitch(3);
    await AppStorage.flush();
    final saved = AppStorage.read('practice/4')!['track']! as Map;
    expect(saved['path'], 'audio/4/track.mp3');
    expect(saved['pitch'], 3);

    // On another score too, once added there.
    t.audio.useWith(t.audio.current!, {9});
    final other = PracticeTools(scoreId: 9);
    addTearDown(other.dispose);
    expect(other.audio.sources.single.name, 'Accompaniment');
  });
}
