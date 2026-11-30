import 'dart:io';

import 'package:encore_sheets/core/library/library.dart';
import 'package:encore_sheets/core/models/item_uid.dart';
import 'package:encore_sheets/core/storage/app_storage.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tmp;

  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('encore_starter');
    await AppStorage.init(dir: tmp);
  });

  tearDown(() async {
    AppStorage.reset();
    Library.shared = Library.sample();
    await tmp.delete(recursive: true);
  });

  const uids = [
    'starter-satie-gymnopedie-1',
    'starter-joplin-entertainer',
    'starter-joplin-pineapple-rag',
    'starter-bach-polonaise-bwv-anh-117a',
    'starter-chopin-etude-op10-no1',
    'starter-bach-flute-partita-bwv-1013',
  ];

  test('a new library holds the starter pieces and setlist', () async {
    await Library.load();
    final lib = Library.shared;
    expect(lib.scores.map((s) => s.uid), [bundledScoreUid, ...uids]);
    for (final s in lib.scores) {
      expect(s.file, 'scores/${s.id}.pdf');
      expect(AppStorage.file(s.file!).existsSync(), isTrue);
      expect(s.title, isNotEmpty);
      expect(s.composer, isNotEmpty);
    }
    final set = lib.setlists.single;
    expect(set.uid, starterSetlistUid);
    expect(set.name, 'Try a setlist');
    expect(set.scores, hasLength(4));
    expect(set.scores.every((s) => s.tags.contains('Piano')), isTrue);
    expect(lib.activeSetlistId, isNull);
    await AppStorage.flush();
  });

  test('two new libraries give the starter set the same uids', () async {
    await Library.load();
    final a = Library.shared.toJson();
    await AppStorage.flush();
    AppStorage.reset();
    final other = await Directory.systemTemp.createTemp('encore_starter_b');
    await AppStorage.init(dir: other);
    await Library.load();
    final b = Library.shared.toJson();
    await AppStorage.flush();
    AppStorage.reset();
    await other.delete(recursive: true);
    await AppStorage.init(dir: tmp);
    List<Object?> ids(Map<String, Object?> j, String key) => [
      for (final x in j[key]! as List) (x as Map)['uid'],
    ];
    expect(ids(a, 'scores'), ids(b, 'scores'));
    expect(ids(a, 'setlists'), ids(b, 'setlists'));
  });

  test('a saved library loads without the starter set', () async {
    AppStorage.write('library', {
      'version': 2,
      'scores': [
        {'id': 1, 'title': 'Minuet', 'uid': bundledScoreUid},
      ],
      'setlists': <Object?>[],
    });
    await AppStorage.flush();
    await Library.load();
    final lib = Library.shared;
    expect(lib.scores.map((s) => s.uid), [bundledScoreUid]);
    expect(lib.setlists, isEmpty);
    expect(AppStorage.file('scores/2.pdf').existsSync(), isFalse);
  });

  test('the starter PDFs exist, are listed and match their page counts', () {
    final pubspec = File('pubspec.yaml').readAsStringSync();
    expect(pubspec, contains('- assets/scores/'));
    for (final (:asset, :score) in starterScores) {
      final bytes = File(asset).readAsBytesSync();
      expect(String.fromCharCodes(bytes.take(4)), '%PDF', reason: asset);
      final counts = RegExp(r'/Count (\d+)')
          .allMatches(String.fromCharCodes(bytes))
          .map((m) => int.parse(m[1]!));
      expect(counts, contains(score.pages), reason: asset);
    }
  });

  test('the starter scores use their own ids after the bundled one', () {
    final ids = [for (final s in starterScores) s.score.id];
    expect(ids, [2, 3, 4, 5, 6, 7]);
    expect(starterSetlist.scoreIds.every(ids.contains), isTrue);
  });
}
