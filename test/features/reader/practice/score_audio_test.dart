import 'package:encore_sheets/features/reader/practice/practice_tools.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  PracticeTools tools() {
    final t = PracticeTools();
    addTearDown(t.dispose);
    return t;
  }

  test('tracks and takes are one list, stepped through round the end', () {
    final a = tools().audio;
    expect(a.sources.map((s) => s.name), [
      'Gould 1981',
      'Take 3',
      'Take 2',
      'Take 1',
    ]);
    expect(a.current!.name, 'Gould 1981');
    a.step(-1);
    expect(a.player.name, 'Take 1');
    a.step(1);
    expect(a.player.name, 'Gould 1981');
  });

  test('settings stay put when another source loads', () {
    final t = tools();
    t.track
      ..setSpeed(0.75)
      ..setPitch(2);
    t.audio.step(1);
    expect(t.track.speed, 0.75);
    expect(t.track.pitch, 2);
  });

  test('each source keeps its own page turns', () {
    final a = tools().audio;
    expect(a.player.cues, hasLength(3));
    a.step(1); // A take: none learnt.
    expect(a.player.cues, isEmpty);
    a.step(-1);
    expect(a.player.cues, hasLength(3));
  });

  test('a take saved to the library can go on other scores', () {
    final a = tools().audio;
    final take = a.sources.firstWhere((s) => s.name == 'Take 3');
    a.choose(take);
    final id = a.saveToLibrary(take);
    expect(a.takes.map((t) => t.name), isNot(contains('Take 3')));
    final saved = a.library.byId(id)!;
    expect(saved.fromTake, isTrue);
    // Still loaded, now as a library track.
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
    // The next source loads in its place.
    expect(a.player.name, 'Take 3');
    a.removeFromScore(a.current!);
    expect(deleted.single.name, 'Take 3');
  });

  test('a removed take comes back with Undo; its file goes later', () async {
    final a = tools().audio;
    final deleted = <Take>[];
    a.deleteFile = deleted.add;
    const wait = Duration(milliseconds: 40);
    final take = a.sources.firstWhere((s) => s.name == 'Take 2');
    final undo = a.removeFromScore(take, undoFor: wait);
    expect(a.takes.map((t) => t.name), ['Take 3', 'Take 1']);
    undo!();
    expect(a.takes.map((t) => t.name), ['Take 3', 'Take 2', 'Take 1']);
    await Future<void>.delayed(wait * 2);
    expect(deleted, isEmpty);
    // Not undone: the file is deleted once the time is up.
    a.removeFromScore(take, undoFor: wait);
    expect(deleted, isEmpty);
    await Future<void>.delayed(wait * 2);
    expect(deleted.single.name, 'Take 2');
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
      ..choose(take)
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
}
