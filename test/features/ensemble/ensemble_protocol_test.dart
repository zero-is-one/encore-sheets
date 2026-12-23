import 'package:encore_sheets/features/ensemble/ensemble_protocol.dart';
import 'package:flutter_test/flutter_test.dart';

/// An entry that counts how often its title is looked at.
class _Counted extends LibraryEntry {
  const _Counted({required super.uid, required super.title});

  static int looks = 0;

  @override
  String get title {
    looks++;
    return super.title;
  }
}

void main() {
  const bach = LibraryEntry(
    uid: 'u1',
    title: 'Prelude in C',
    composer: 'Bach',
    genre: 'Baroque',
    tags: ['warm-up', 'piano'],
  );
  const satie = LibraryEntry(
    uid: 'u2',
    title: 'Gymnopédie 1',
    composer: 'Satie',
    tags: ['gig'],
  );

  test('the shared library keeps only scores on every device', () {
    final other = [
      // A copy made elsewhere: another uid, the same title.
      const LibraryEntry(uid: 'x9', title: 'prelude in c'),
      const LibraryEntry(uid: 'u3', title: 'Clair de lune'),
    ];
    expect(
      sharedEntries([
        [satie, bach],
        other,
      ]).map((e) => e.title),
      ['Prelude in C'],
    );
    expect(
      sharedEntries([
        [satie, bach],
      ]).map((e) => e.title),
      ['Gymnopédie 1', 'Prelude in C'],
    );
    expect(sharedEntries(const []), isEmpty);
  });

  test('big libraries are not compared score by score', () {
    const n = 500;
    List<LibraryEntry> library(String name) => [
      for (var i = 0; i < n; i++)
        _Counted(uid: '$name$i', title: '${i.isEven ? name : ''} $i'),
    ];
    final both = [library('a'), library('b')];
    _Counted.looks = 0;
    expect(sharedEntries(both), hasLength(n ~/ 2));
    expect(_Counted.looks, lessThan(n * 20));
  });

  test('scores browse by composer, genre and tag', () {
    final all = [bach, satie];
    expect(groupByFacet(all, LibraryFacet.composer).keys, ['Bach', 'Satie']);
    expect(groupByFacet(all, LibraryFacet.genre).keys, ['Baroque']);
    expect(groupByFacet(all, LibraryFacet.tag).keys, [
      'gig',
      'piano',
      'warm-up',
    ]);
    expect(bach.matches('BACH'), isTrue);
    expect(bach.matches('warm'), isTrue);
    expect(satie.matches('bach'), isFalse);
  });

  test('library entries and statuses survive the wire', () {
    final e = LibraryEntry.fromJson(bach.toJson());
    expect(e.tags, ['warm-up', 'piano']);
    expect(
      (e.uid, e.title, e.composer, e.genre),
      ('u1', 'Prelude in C', 'Bach', 'Baroque'),
    );
    const s = PeerStatus(
      name: 'Stage',
      portrait: true,
      page: 3,
      pages: 9,
      halfTurns: true,
      spread: true,
      right: false,
    );
    final back = PeerStatus.fromJson('Stage', s.toJson());
    expect(
      (back.portrait, back.page, back.pages, back.halfTurns, back.right),
      (true, 3, 9, true, false),
    );
  });

  test('a spread follower shows the page beside the leader', () {
    expect(spreadPage(0, right: true, pages: 4), 1);
    expect(spreadPage(3, right: true, pages: 4), isNull);
    expect(spreadPage(2, right: false, pages: 4), 1);
    expect(spreadPage(0, right: false, pages: 4), isNull);
  });

  test('a tap finds the nearest link or button within reach', () {
    final marks = [const Offset(0.2, 0.2), const Offset(0.8, 0.5)];
    expect(hitMark(marks, const Offset(0.21, 0.2), 0.75), 0);
    expect(hitMark(marks, const Offset(0.79, 0.51), 0.75), 1);
    expect(hitMark(marks, const Offset(0.5, 0.5), 0.75), isNull);
  });
}
