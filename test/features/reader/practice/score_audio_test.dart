import 'dart:async';

import 'package:encore_sheets/core/storage/pending_files.dart';
import 'package:encore_sheets/core/unsaved_work.dart';
import 'package:encore_sheets/features/reader/practice/audio/mic.dart';
import 'package:encore_sheets/features/reader/practice/audio/one_at_a_time.dart';
import 'package:encore_sheets/features/reader/practice/practice_tools.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:record/record.dart';

import 'player_fake.dart';

/// A recorder whose microphone opens, and file closes, when told to.
class _SlowRecorder extends TakeRecorder {
  final opened = Completer<bool>();
  final written = Completer<String?>();
  int starts = 0;
  int stops = 0;

  @override
  Future<bool> start(String path) {
    starts++;
    return opened.future;
  }

  @override
  Future<String?> stop() {
    stops++;
    return written.future;
  }

  @override
  Future<void> dispose() async {}
}

void main() {
  tearDown(UnsavedWork.closers.clear);

  test('a second tap while the microphone opens changes nothing', () async {
    final rec = _SlowRecorder();
    final a = ScoreAudio(scoreId: 1, recorder: rec)
      ..newTakePath = () => 'take.m4a';
    addTearDown(a.dispose);
    final first = a.toggleRecording();
    await a.toggleRecording();
    expect((rec.starts, rec.stops), (1, 0));
    expect(a.recording, isNotNull);
    expect(a.takes, isEmpty);
    rec.opened.complete(true);
    await first;
    expect(a.recording, isNotNull);
    await a.toggleRecording();
    expect(rec.stops, 1);
    expect(a.takes, hasLength(1));
  });

  test('the first take loads once its file is written', () async {
    final rec = _SlowRecorder()..opened.complete(true);
    final a = ScoreAudio(scoreId: 1, recorder: rec)
      ..newTakePath = () => 'take.m4a';
    addTearDown(a.dispose);
    await a.toggleRecording();
    await a.toggleRecording();
    expect(a.player.linked, isFalse);
    rec.written.complete('take.m4a');
    await pumpEventQueue();
    expect(a.player.name, 'Recording 1');
  });

  group('closing the app', () {
    late _SlowRecorder rec;
    late ScoreAudio a;
    late List<int> saved;
    void open() {
      rec = _SlowRecorder()..opened.complete(true);
      saved = [];
      a = ScoreAudio(scoreId: 1, recorder: rec)
        ..newTakePath = (() => 'take.m4a')
        ..onSaved = (() => saved.add(a.takes.length));
    }

    test('keeps the take being recorded, once its file is written', () async {
      open();
      addTearDown(a.dispose);
      await a.toggleRecording();
      // A link may leave the score open: it goes on recording.
      expect(UnsavedWork.save(), isNull);
      expect(a.recording, isNotNull);

      var closed = false;
      final closing = UnsavedWork.saveAll().then((_) => closed = true);
      await pumpEventQueue();
      expect((rec.stops, closed, saved.length), (1, false, 0));
      rec.written.complete('take.m4a');
      await closing;
      expect(saved.first, 1);
      expect(a.takes.single.path, 'take.m4a');
      expect(UnsavedWork.closers, isEmpty);
    });

    test('waits for a take just stopped, and adds it once', () async {
      open();
      addTearDown(a.dispose);
      await a.toggleRecording();
      await a.toggleRecording();
      final closing = UnsavedWork.saveAll();
      rec.written.complete('take.m4a');
      await closing;
      expect((rec.stops, a.takes.length, saved.first), (1, 1, 1));
    });

    testWidgets('saves the take if the recorder never answers', (tester) async {
      open();
      await a.toggleRecording();
      var closed = false;
      unawaited(a.finishRecording()!.then((_) => closed = true));
      await tester.pump(const Duration(seconds: 1));
      expect((closed, saved.length), (false, 0));
      await tester.pump(const Duration(seconds: 2));
      expect(closed, isTrue);
      expect(saved, [1]);
      rec.written.complete(null);
      a.dispose();
      await tester.pump();
      expect(UnsavedWork.closers, isEmpty);
    });
  });

  test('a stop waits for a start under way', () async {
    final done = <String>[];
    final started = Completer<void>();
    final turns = OneAtATime();
    unawaited(
      turns.run(() async {
        await started.future;
        done.add('start');
      }),
    );
    final stop = turns.run(() async => done.add('stop'));
    started.complete();
    await stop;
    expect(done, ['start', 'stop']);
  });

  test('undoing the removal of the loaded take keeps its page turns', () {
    final t = PracticeTools();
    addTearDown(t.dispose);
    final a = t.audio;
    final take = a.sources.firstWhere((s) => s.name == 'Recording 3');
    a.playOnly(take);
    a.player.cues.add((page: 2, at: const Duration(seconds: 5)));
    final undo = a.removeFromScore(take, undoFor: const Duration(seconds: 5))!;
    undo();
    expect(a.cuesFor(take.key), [(page: 2, at: const Duration(seconds: 5))]);
  });

  PracticeTools tools() {
    final t = PracticeTools();
    addTearDown(t.dispose);
    return t;
  }

  test('files and recordings are one list, any of them ticked', () {
    final a = tools().audio;
    expect(a.sources.map((s) => s.name), [
      'Gould 1981',
      'Recording 1',
      'Recording 2',
      'Recording 3',
    ]);
    expect(a.playing.map((s) => s.name), ['Gould 1981']);
    a.toggleTick(a.sources.last);
    expect(a.player.name, 'Gould 1981 + Recording 3');
    a.toggleTick(a.sources.first);
    expect(a.player.name, 'Recording 3');
    a.toggleTick(a.sources.last);
    expect((a.current, a.player.linked), (null, false));
  });

  test('one after another, in the order the list is dragged into', () {
    final a = tools().audio;
    a
      ..toggleTick(a.sources.last)
      ..setInOrder(true);
    List<String> steps() => [
      for (final s in a.player.steps) s.voices.single.name,
    ];
    expect(steps(), ['Gould 1981', 'Recording 3']);
    a.moveSource(3, 0);
    expect(a.sources.first.name, 'Recording 3');
    expect(steps(), ['Recording 3', 'Gould 1981']);
  });

  test('a loop is kept, and ticks its audio when used', () {
    final a = tools().audio;
    a.player.makeLoop(const Duration(seconds: 5), const Duration(seconds: 9));
    a.keepLoop('Loop 1');
    expect(a.loopIsKept, isTrue);
    final kept = a.loopsHere.single;
    expect(a.isLooping(kept), isTrue);
    a.player.clearLoop();
    expect((a.loopIsKept, a.isLooping(kept)), (false, false));
    a
      ..playOnly(a.sources.last)
      ..useLoop(kept);
    expect(a.current!.name, 'Gould 1981');
    expect(a.player.loopA, const Duration(seconds: 5));
    expect((a.player.looping, a.player.playing), (true, true));
    // Again: it goes on without the loop.
    a.useLoop(kept);
    expect((a.player.looping, a.player.playing), (false, true));
    a.player.pause();
    // Removed audio takes its loops out of sight.
    a.removeFromScore(a.sources.first);
    expect(a.loopsHere, isEmpty);
  });

  test('a loop of several plays all of them again', () {
    for (final inOrder in [false, true]) {
      final a = tools().audio;
      a
        ..toggleTick(a.sources.last)
        ..setInOrder(inOrder);
      final both = [for (final s in a.playing) s.key];
      a.player.makeLoop(const Duration(minutes: 1), const Duration(minutes: 4));
      a.keepLoop('Both');
      final kept = a.loopsHere.single;
      for (final off in both) {
        a.toggleTick(a.sources.firstWhere((s) => s.key == off));
        expect(a.isLooping(kept), isFalse);
        a.useLoop(kept);
        expect([for (final s in a.playing) s.key], both);
        expect(a.isLooping(kept), isTrue);
      }
      // Also played the other way since.
      a
        ..setInOrder(!inOrder)
        ..player.clearLoop()
        ..useLoop(kept);
      expect((a.inOrder, a.isLooping(kept)), (inOrder, true));
      a.player.pause();
    }
  });

  test('a loop of audio one after another puts it back in its order', () {
    final a = tools().audio;
    a
      ..toggleTick(a.sources.last)
      ..setInOrder(true);
    a.player.makeLoop(const Duration(minutes: 3), const Duration(minutes: 4));
    a.keepLoop('Both');
    final kept = a.loopsHere.single;
    a.player.clearLoop();
    a.moveSource(3, 0);
    expect(a.placeOf(kept), isNull);
    a.useLoop(kept);
    expect((a.isLooping(kept), a.player.playing), (true, true));
    expect(a.player.position, const Duration(minutes: 3));
    // The others stay where they are.
    expect(
      [for (final s in a.sources) s.name],
      ['Gould 1981', 'Recording 3', 'Recording 1', 'Recording 2'],
    );
    a.player.pause();
  });

  test("a recording's real length counts, with the loop after it", () async {
    Duration ms(int n) => Duration(milliseconds: n);
    final real = {'one.m4a': ms(15400), 'two.m4a': ms(60000)};
    final a = ScoreAudio(
      scoreId: 9,
      player: AudioTrack(testPlayer: (path) => FakePlayer(real[path]!)),
    );
    addTearDown(a.dispose);
    // Timed in whole seconds.
    a.takes.addAll([
      (name: 'One', length: ms(15000), path: 'one.m4a'),
      (name: 'Two', length: ms(60000), path: 'two.m4a'),
    ]);
    final one = a.sources.first;
    a
      ..setInOrder(true)
      ..ticked.addAll([for (final s in a.sources) s.key])
      ..refresh();
    a.player.makeLoop(ms(12000), ms(25000));
    a.keepLoop('Across');
    a.player.makeLoop(ms(20000), ms(25000));
    // A sync may be writing just then: nothing is saved over that.
    var saves = 0;
    a.onSaved = () => saves++;
    await pumpEventQueue();
    expect((a.takes.first.length, a.player.loopA), (ms(15400), ms(20400)));
    expect(saves, 0);
    expect(a.placeOf(a.loops.single), (ms(12000), ms(25400)));
    // Listed before that, it's still the same one.
    a.rename(one, 'First');
    expect(a.takes.first, (name: 'First', length: ms(15400), path: 'one.m4a'));
    a.removeFromScore(one);
    expect(a.takes.single.name, 'Two');
  });

  test(
    'a loop kept ends with its audio, however long that turns out',
    () async {
      Duration ms(int n) => Duration(milliseconds: n);
      // In order or together, how long the first two really are, the loop
      // (each said fifteen seconds), and its end then.
      for (final (inOrder, one, two, loop, end) in [
        (true, 15000, 14600, (10000, 30000), 29600),
        (true, 15400, 14600, (10000, 30000), 30000),
        (true, 15400, 14600, (10000, 29000), 29400),
        (false, 14800, 14600, (10000, 15000), 14800),
      ]) {
        final real = {'1.m4a': ms(one), '2.m4a': ms(two), '3.m4a': ms(15000)};
        final a = ScoreAudio(
          scoreId: 9,
          player: AudioTrack(testPlayer: (path) => FakePlayer(real[path]!)),
        );
        addTearDown(a.dispose);
        a.takes.addAll([
          for (final path in real.keys)
            (name: path, length: ms(15000), path: path),
        ]);
        a
          ..setInOrder(inOrder)
          ..ticked.addAll([
            for (final s in a.sources.take(inOrder ? 3 : 2)) s.key,
          ])
          ..refresh();
        a.player.makeLoop(ms(loop.$1), ms(loop.$2));
        a.keepLoop('Kept');
        final kept = a.loops.single;
        expect(kept.keys, hasLength(2));
        await pumpEventQueue();
        expect(a.placeOf(kept), (ms(loop.$1), ms(end)));
        // The one set is the same still.
        expect(a.loopIsKept, isTrue);
        a.player.clearLoop();
        a.useLoop(kept);
        expect(a.isLooping(kept), isTrue);
        a.player.pause();
      }
    },
  );

  test('a loop kept from audio together is found one after another', () {
    // Recording 2 (0:58), before Gould (3:05).
    final a = tools().audio..moveSource(2, 0);
    a.toggleTick(a.sources.first);
    expect(a.playing.map((s) => s.name), ['Recording 2', 'Gould 1981']);
    a.player.makeLoop(const Duration(seconds: 90), const Duration(seconds: 95));
    a.keepLoop('Loop 1');
    final kept = a.loopsHere.single;
    a.setInOrder(true);
    expect(a.player.loopA, const Duration(seconds: 58 + 90));
    expect(a.isLooping(kept), isTrue);
    a.player.clearLoop();
    a.useLoop(kept);
    // Together again, as it was kept.
    expect(a.player.now.voices, hasLength(2));
    expect(a.player.loopA, const Duration(seconds: 90));
    a.player.pause();
  });

  test('settings stay put when another source loads', () {
    final t = tools();
    t.track
      ..setSpeed(0.75)
      ..setPitch(2);
    t.audio.playOnly(t.audio.sources.last);
    expect(t.track.speed, 0.75);
    expect(t.track.pitch, 2);
  });

  test('each source keeps its own page turns', () {
    final a = tools().audio;
    expect(a.player.cues, hasLength(3));
    a.playOnly(a.sources.last); // A recording: none learnt.
    expect(a.player.cues, isEmpty);
    a.playOnly(a.sources.first);
    expect(a.player.cues, hasLength(3));
  });

  test('a take saved to the library can go on other scores', () {
    final a = tools().audio;
    final take = a.sources.firstWhere((s) => s.name == 'Recording 3');
    a.playOnly(take);
    final id = a.saveToLibrary(take);
    expect(a.takes.map((t) => t.name), isNot(contains('Recording 3')));
    final saved = a.library.byId(id)!;
    expect(saved.fromTake, isTrue);
    // Still ticked, now from the library.
    expect(a.current!.libraryId, id);
    a.useWith(a.current!, {5, 6});
    expect(saved.scores, {0, 5, 6});
  });

  test('removing a track keeps it in the library; a take is deleted', () {
    final a = tools().audio;
    final deleted = <Take>[];
    a.deleteFile = deleted.add;
    final track = a.sources.first;
    a.removeFromScore(track);
    expect(a.library.byId(track.libraryId!), isNotNull);
    expect(a.sources.map((s) => s.name), isNot(contains('Gould 1981')));
    // The first that's left plays in its place.
    expect(a.player.name, 'Recording 1');
    a.removeFromScore(a.current!);
    expect(deleted.single.name, 'Recording 1');
  });

  test('a closed score no longer hears of audio changed or arrived', () {
    final library = AudioLibrary.sample(score: 1);
    // One that's here by now, and audio taken off.
    const file = 'pubspec.yaml';
    const key = 'lib:${AudioLibrary.sampleId}';
    final a = ScoreAudio(scoreId: 1, library: library)
      ..awayTakes.add(file)
      ..ticked.add(key)
      ..dispose();
    library.detach(AudioLibrary.sampleId, 1);
    expect(a.ticked, {key});
    PendingFiles.shared.replace(const []);
    expect(a.awayTakes, {file});
  });

  test('nothing else starts when what plays is taken off', () {
    final a = tools().audio;
    final [track, one, two, _] = a.sources;
    a
      ..playOnly(one)
      ..toggleTick(two)
      ..player.play()
      ..removeFromScore(two);
    // The other one ticked plays on.
    expect((a.player.name, a.player.playing), ('Recording 1', true));
    a.removeFromScore(one);
    expect((a.player.name, a.player.playing), ('Gould 1981', false));
    // Nor when it goes in the library.
    a.player.play();
    a.library.setScores(track.libraryId!, {});
    expect((a.player.name, a.player.playing), ('Recording 3', false));
  });

  test('a removed take comes back with Undo; its file goes later', () async {
    final a = tools().audio;
    final deleted = <Take>[];
    a.deleteFile = deleted.add;
    const wait = Duration(milliseconds: 40);
    final take = a.sources.firstWhere((s) => s.name == 'Recording 2');
    final undo = a.removeFromScore(take, undoFor: wait);
    expect(a.takes.map((t) => t.name), ['Recording 1', 'Recording 3']);
    undo!();
    expect(a.takes.map((t) => t.name), [
      'Recording 1',
      'Recording 2',
      'Recording 3',
    ]);
    await Future<void>.delayed(wait * 2);
    expect(deleted, isEmpty);
    // Not undone: the file is deleted once the time is up.
    a.removeFromScore(take, undoFor: wait);
    expect(deleted, isEmpty);
    await Future<void>.delayed(wait * 2);
    expect(deleted.single.name, 'Recording 2');
  });

  test('library tracks are added, and renamed everywhere', () {
    final a = tools().audio;
    final other = a.library.items.firstWhere((i) => !i.scores.contains(0));
    a.addFromLibrary([other.id]);
    final s = a.sources.firstWhere((s) => s.libraryId == other.id);
    a.rename(s, '  Duet part ');
    expect(a.library.byId(other.id)!.name, 'Duet part');
    final take = a.sources.firstWhere((s) => s.take != null);
    a
      ..playOnly(take)
      ..rename(take, 'Clean run');
    expect(a.player.name, 'Clean run');
    expect(a.current!.name, 'Clean run');
  });

  test('audio playing with Stay on this score holds the score', () {
    final t = tools();
    expect(t.holdsScore, isFalse);
    t.track.setStayOnScore(true);
    expect(t.holdsScore, isFalse);
    t.toggleTrack();
    expect(t.holdsScore, isTrue);
    t.toggleTrack();
  });

  testWidgets('a take is timed from when the microphone opens', (tester) async {
    final rec = _SlowRecorder();
    final a = ScoreAudio(scoreId: 1, recorder: rec)
      ..newTakePath = () => 'take.m4a';
    final first = a.toggleRecording();
    // The system is asking for the microphone.
    await tester.pump(const Duration(seconds: 10));
    expect(a.recording, Duration.zero);
    rec.opened.complete(true);
    await first;
    await tester.pump(const Duration(seconds: 3));
    expect(a.recording, const Duration(seconds: 3));
    await a.toggleRecording();
    expect(a.takes.single.length, const Duration(seconds: 3));
    a.dispose();
  });

  group('the recorder', () {
    Future<(_SlowRecorder, ScoreAudio)> record(WidgetTester tester) async {
      final rec = _SlowRecorder()..opened.complete(true);
      final a = ScoreAudio(scoreId: 1, recorder: rec)
        ..newTakePath = () => 'take.m4a';
      await a.toggleRecording();
      await tester.pump(const Duration(seconds: 2));
      return (rec, a);
    }

    testWidgets('pausing by itself stops the clock', (tester) async {
      final (rec, a) = await record(tester);
      rec.onState!(RecordState.pause);
      await tester.pump(const Duration(seconds: 2));
      expect(a.recording, const Duration(seconds: 2));
      rec.onState!(RecordState.record);
      await tester.pump(const Duration(seconds: 4));
      expect(a.recording, const Duration(seconds: 6));
      a.dispose();
    });

    testWidgets('staying paused finishes the take', (tester) async {
      final (rec, a) = await record(tester);
      rec.onState!(RecordState.pause);
      await tester.pump(const Duration(seconds: 4));
      expect(a.recording, isNull);
      expect(a.takes.single.length, const Duration(seconds: 2));
      expect(rec.stops, 1);
      a.dispose();
      await tester.pump(const Duration(seconds: 2));
    });

    testWidgets('ending by itself finishes the take', (tester) async {
      final (rec, a) = await record(tester);
      rec.onState!(RecordState.stop);
      expect(a.recording, isNull);
      expect(a.takes, hasLength(1));
      a.dispose();
      await tester.pump(const Duration(seconds: 2));
    });
  });
}
