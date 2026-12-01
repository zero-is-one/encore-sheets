import 'package:encore_sheets/core/library/library.dart';
import 'package:encore_sheets/core/models/score.dart';
import 'package:encore_sheets/core/models/setlist.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late Library lib;
  setUp(() => lib = Library.shared = Library.sample());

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
    expect(lib.byId(s.id).libraries, [a.uid, b.uid]);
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

  test('deleting a library keeps its scores and setlists', () {
    final band = lib.addLibrary('Band');
    final s = lib.scores.first;
    lib.setScoresInLibrary([s.id], band.uid, on: true);
    final l = lib.saveSetlist(
      const Setlist(id: 'new', name: 'Gig', meta: '', scoreIds: []),
    );
    final count = lib.scores.length;
    lib.deleteLibrary(band.uid);
    expect(lib.libraries, isEmpty);
    expect(lib.current, '');
    expect(lib.scores.length, count);
    expect(lib.byId(s.id).libraries, isEmpty);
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
    expect(back.libraries.single.name, 'Band');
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
    expect(item.libraries, [band.uid]);
  });
}
