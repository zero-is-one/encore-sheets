import 'package:encore_sheets/core/library/library.dart';
import 'package:encore_sheets/core/models/music_library.dart';
import 'package:encore_sheets/core/models/score.dart';
import 'package:encore_sheets/core/models/setlist.dart';
import 'package:flutter_test/flutter_test.dart';

const _my = MusicLibrary.starterUid;

void main() {
  late Library lib;
  setUp(() => lib = Library.shared = Library.sample());

  test('a library starts with My library, which shows everything', () {
    expect(lib.libraries.map((l) => l.uid), [_my]);
    expect(lib.hasOneLibrary, isTrue);
    expect(lib.current, '');
    expect(lib.visibleScores.length, lib.scores.length);
    lib.switchLibrary(_my);
    expect(lib.current, '');
    lib.add(Score(id: lib.nextScoreId, title: 'New chart'));
    expect(lib.scores.first.libraries, [_my]);
  });

  test('the second library leaves My library holding everything', () {
    final count = lib.scores.length;
    final band = lib.addLibrary('Band');
    expect(lib.hasOneLibrary, isFalse);
    expect(lib.current, band.uid);
    lib.switchLibrary(_my);
    expect(lib.visibleScores.length, count);
    expect(lib.visibleSetlists.length, lib.setlists.length);
  });

  test('nor does it leave out what is in one deleted elsewhere', () {
    final [s, t, ...] = lib.scores;
    lib
      ..deleteSyncedLibrary('gone', DateTime.now())
      ..update(s.copyWith(libraries: ['gone']))
      ..update(t.copyWith(libraries: ['gone', _my]))
      ..saveSetlist(lib.setlists.first.copyWith(library: 'gone'))
      ..addLibrary('Band');
    expect(lib.byId(s.id).libraries, [_my]);
    expect(lib.byId(t.id).libraries, ['gone', _my]);
    expect(lib.setlists.map((l) => l.library), everyElement(_my));
  });

  test('what is in a library still to come shows in the first, and stays '
      'where it is', () {
    final band = lib.addLibrary('Band');
    final [s, t, u, ...] = lib.scores;
    final setlist = lib.setlists.first.id;
    lib
      ..update(s.copyWith(libraries: ['later']))
      ..update(t.copyWith(libraries: ['later', band.uid]))
      ..update(u.copyWith(libraries: []))
      ..saveSetlist(lib.setlists.first.copyWith(library: 'later'));
    void shows() {
      List<int> of(Iterable<Score> scores) => [
        for (final x in scores)
          if ([s.id, t.id, u.id].contains(x.id)) x.id,
      ];
      lib.switchLibrary(_my);
      expect(of(lib.visibleScores), [s.id]);
      expect(of(lib.scoresInLibrary(_my)), [s.id]);
      expect(lib.inCurrent(lib.byId(s.id)), isTrue);
      expect(lib.visibleSetlists.map((l) => l.id), contains(setlist));
      lib.switchLibrary(band.uid);
      expect(of(lib.visibleScores), [t.id]);
      expect(lib.visibleSetlists, isEmpty);
      expect(lib.byId(s.id).libraries, ['later']);
      expect(lib.setlistById(setlist)!.library, 'later');
    }

    shows();
    // In and out of the Trash.
    lib
      ..trashScores([s.id])
      ..recover(s.id)
      ..deleteSetlist(setlist)
      ..recoverSetlist(setlist);
    shows();
    // Down to one library and up again.
    lib
      ..deleteLibrary(band.uid)
      ..addLibrary('Choir');
    expect(lib.byId(s.id).libraries, ['later']);
    expect(lib.byId(u.id).libraries, [_my]);
    expect(lib.setlistById(setlist)!.library, 'later');
    lib.putSyncedLibrary(const MusicLibrary(uid: 'later', name: 'Later'));
    expect(lib.showsIn(lib.byId(s.id), _my), isFalse);
    expect(lib.setlistShowsIn(lib.setlistById(setlist)!, _my), isFalse);
  });

  test('the last library cannot be deleted; one left shows all', () {
    lib.deleteLibrary(_my);
    expect(lib.libraries.map((l) => l.uid), [_my]);
    final band = lib.addLibrary('Band');
    final s = lib.scores.first;
    lib
      ..setScoresInLibrary([s.id], _my, on: false)
      ..setScoresInLibrary([s.id], band.uid, on: true)
      ..switchLibrary(_my)
      ..deleteLibrary(_my);
    expect(lib.libraries.map((l) => l.uid), [band.uid]);
    expect(lib.current, '');
    expect(lib.visibleScores.length, lib.scores.length);
  });

  test('a library deleted elsewhere down to none brings back My library', () {
    final band = lib.addLibrary('Band');
    lib
      ..deleteSyncedLibrary(_my, DateTime.now())
      ..deleteSyncedLibrary(band.uid, DateTime.now());
    expect(lib.libraries.map((l) => l.uid), [_my]);
    expect(lib.deletedLibraries.keys, [band.uid]);
  });

  test('My library saves with its name empty until renamed', () {
    final back = Library.fromJson(lib.toJson());
    expect(back.libraries.single.name, '');
    lib.renameLibrary(_my, ' Home ');
    expect(Library.fromJson(lib.toJson()).libraries.single.name, 'Home');
  });

  test('All Libraries shows everything; a new library starts empty', () {
    expect(lib.current, '');
    expect(lib.visibleScores.length, lib.scores.length);
    expect(lib.visibleSetlists.length, lib.setlists.length);
    final band = lib.addLibrary('  Big Band ');
    expect(band.name, 'Big Band');
    expect(lib.current, band.uid);
    expect(lib.visibleScores, isEmpty);
    expect(lib.visibleSetlists, isEmpty);
    lib.switchLibrary('');
    expect(lib.visibleScores.length, lib.scores.length);
  });

  test('a score can be in several libraries', () {
    final a = lib.addLibrary('A');
    final b = lib.addLibrary('B');
    final s = lib.scores.first;
    lib
      ..setScoresInLibrary([s.id], a.uid, on: true)
      ..setScoresInLibrary([s.id], b.uid, on: true);
    expect(lib.byId(s.id).libraries, [_my, a.uid, b.uid]);
    lib.switchLibrary(a.uid);
    expect(lib.visibleScores.map((x) => x.id), [s.id]);
    lib.switchLibrary(b.uid);
    expect(lib.visibleScores.map((x) => x.id), [s.id]);
    lib.setScoresInLibrary([s.id], b.uid, on: false);
    expect(lib.visibleScores, isEmpty);
  });

  test('new scores and setlists go into the current library', () {
    final band = lib.addLibrary('Band');
    lib.add(Score(id: lib.nextScoreId, title: 'New chart'));
    expect(lib.scores.first.libraries, [band.uid]);
    final l = lib.saveSetlist(
      const Setlist(id: 'new', name: 'Gig', meta: '', scoreIds: []),
    );
    expect(l.library, band.uid);
    // An editor saving it without its library doesn't move it.
    final edited = lib.saveSetlist(l.copyWith(name: 'Gig 2', library: ''));
    expect(edited.library, band.uid);
    expect(lib.visibleSetlists.map((x) => x.id), [l.id]);
  });

  test('a setlist can move to another library', () {
    final band = lib.addLibrary('Band');
    final l = lib.setlists.first;
    lib.moveSetlistToLibrary(l.id, band.uid);
    expect(lib.visibleSetlists.map((x) => x.id), [l.id]);
    lib.switchLibrary('');
    expect(lib.visibleSetlists.length, lib.setlists.length);
  });

  test('each library has its own recents', () {
    final a = lib.addLibrary('A');
    final [s1, s2, ...] = lib.scores;
    lib.setScoresInLibrary([s1.id, s2.id], a.uid, on: true);
    lib.opened(s2.id);
    lib.opened(s1.id);
    expect(lib.visibleScores.map((x) => x.id), [s1.id, s2.id]);
    lib.switchLibrary('');
    lib.opened(s2.id);
    expect(lib.visibleScores.first.id, s2.id);
    lib.switchLibrary(a.uid);
    expect(lib.visibleScores.map((x) => x.id), [s1.id, s2.id]);
  });

  test('a score opened but not as a recent stays where it was', () {
    final a = lib.addLibrary('A');
    final [s1, s2, ...] = lib.scores;
    lib.setScoresInLibrary([s1.id, s2.id], a.uid, on: true);
    lib.opened(s2.id);
    lib.opened(s1.id);
    final at = lib.scores.firstWhere((x) => x.id == s2.id).openedAt;
    lib.opened(s2.id, recent: false);
    expect(lib.openId, s2.id);
    expect(lib.visibleScores.map((x) => x.id), [s1.id, s2.id]);
    expect(lib.scores.firstWhere((x) => x.id == s2.id).openedAt, at);
    lib.switchLibrary('');
    lib.opened(s2.id, recent: false);
    expect(lib.visibleScores.first.id, isNot(s2.id));
  });

  test('deleting a library keeps its scores and setlists', () {
    final band = lib.addLibrary('Band');
    final s = lib.scores.first;
    lib.setScoresInLibrary([s.id], band.uid, on: true);
    final l = lib.saveSetlist(
      const Setlist(id: 'new', name: 'Gig', meta: '', scoreIds: []),
    );
    final count = lib.scores.length;
    lib.deleteLibrary(band.uid);
    expect(lib.libraries.map((l) => l.uid), [_my]);
    expect(lib.current, '');
    expect(lib.scores.length, count);
    expect(lib.byId(s.id).libraries, [_my]);
    expect(lib.setlistById(l.id)?.library, '');
    expect(lib.deletedLibraries.keys, [band.uid]);
  });

  test('libraries, the current one and recents survive saving', () {
    final band = lib.addLibrary('Band');
    final s = lib.scores.last;
    lib
      ..setScoresInLibrary([s.id], band.uid, on: true)
      ..opened(s.id);
    final back = Library.fromJson(lib.toJson());
    expect(back.libraries.map((l) => l.name), ['', 'Band']);
    expect(back.current, band.uid);
    expect(back.visibleScores.map((x) => x.id), [s.id]);
  });

  test('an unknown current library falls back to All Libraries', () {
    final json = lib.toJson()..['current'] = 'gone';
    expect(Library.fromJson(json).current, '');
  });

  test('items start in their book libraries', () {
    final band = lib.addLibrary('Band');
    final book = lib.scores.first;
    lib.setScoresInLibrary([book.id], band.uid, on: true);
    final item = lib.addItem(lib.byId(book.id), title: 'A', from: 0, to: 0);
    expect(item.libraries, [_my, band.uid]);
  });
}
