import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:encore_sheets/core/library/file_hash.dart';
import 'package:encore_sheets/core/library/library.dart';
import 'package:encore_sheets/core/library/library_import.dart';
import 'package:encore_sheets/core/models/score.dart';
import 'package:encore_sheets/core/models/score_section.dart';
import 'package:encore_sheets/core/storage/app_storage.dart';
import 'package:encore_sheets/core/storage/backup.dart';
import 'package:encore_sheets/core/storage/edit_hold.dart';
import 'package:encore_sheets/features/sync/local/applier.dart';
import 'package:encore_sheets/features/sync/local/local_side.dart';
import 'package:encore_sheets/features/sync/local/section_stamper.dart';
import 'package:encore_sheets/features/sync/model/snapshot.dart';
import 'package:encore_sheets/features/sync/model/sync_plan.dart';
import 'package:encore_sheets/features/sync/run/staging.dart';
import 'package:encore_sheets/features/sync/run/sync_peer.dart';
import 'package:flutter_test/flutter_test.dart';

/// What happens in the library while a sync makes its changes.
void main() {
  late Directory tmp;

  setUp(() async {
    tmp = Directory.systemTemp.createTempSync('encore-meanwhile-');
    await AppStorage.init(dir: tmp);
    await Library.load();
    SectionStamper.install();
  });

  tearDown(() async {
    await AppStorage.flush();
    await Library.close();
    AppStorage.reset();
    tmp.deleteSync(recursive: true);
  });

  final at = DateTime.now().toUtc().subtract(const Duration(hours: 1));
  Uint8List pdf(int seed) =>
      Uint8List.fromList(List.generate(2000, (i) => i % seed));

  final incoming = FileRef(hash: hashBytes(pdf(99)), size: 2000);

  Future<Score> import(int seed) => Library.shared.importPdf(
    pdf(seed),
    fileName: 'Piece $seed.pdf',
    pages: 1,
  );

  Map<String, Object?> ink(double x) => {
    '0': [
      {
        'k': 'pen',
        'l': 0,
        'c': 4278190080,
        'w': 2.0,
        'p': [x, x, 0.9, 0.9],
      },
    ],
  };

  SectionValue value(Object? data) => SectionValue(at: at, data: data);

  /// Puts [parts] in [s], then adds a new score ([added] of them), doing
  /// [meanwhile] as its PDF is looked for.
  Future<void> sync(
    Score s,
    Map<ScoreSection, SectionValue> parts,
    void Function() meanwhile, {
    Future<void> Function(SidePlan plan)? check,
    int added = 1,
  }) async {
    final file = File('${tmp.path}/in.pdf')..writeAsBytesSync(pdf(99));
    var asked = false;
    await LocalApplier(
      files: (_) {
        if (!asked) meanwhile();
        asked = true;
        return file;
      },
      fingerprints: LocalSide().fingerprints,
    ).apply(
      SidePlan()
        ..ops.addAll([
          PutScore(
            SideScore(uid: s.uid, title: s.title, sections: parts),
            isNew: false,
          ),
          for (var i = 0; i < added; i++)
            PutScore(
              SideScore(
                uid: i == 0 ? 'new' : 'new$i',
                title: 'New',
                sections: {
                  ScoreSection.document: value({
                    'pages': 1,
                    'pdf': incoming.toJson(),
                  }),
                },
              ),
              isNew: true,
            ),
        ]),
      check: check,
    );
    await AppStorage.flush();
  }

  test('a restore waits for the changes being made', () async {
    final s = await import(251);
    final backup = await Backups.create(full: true);
    final before = Library.shared;
    late Future<void> restored;
    // Enough of them for the restore to be done first, if it didn't wait.
    await sync(
      s,
      {ScoreSection.annotations: value(ink(0.1))},
      () => restored = Zone.root.run(() => Backups.restore(backup)),
      added: 300,
    );
    expect(Library.shared, same(before));
    await restored;
    expect(Library.shared.scores.single.uid, s.uid);
    expect(AppStorage.read('ink/${s.id}'), isNull);
    // The PDF that came was for the library before.
    expect(Directory(AppStorage.file('scores').path).listSync(), hasLength(1));
  });

  test('changes planned before a restore are not made after it', () async {
    final s = await import(251);
    final backup = await Backups.create(full: true);
    final side = LocalSide();
    await side.snapshot();
    unawaited(Backups.restore(backup));
    await expectLater(
      sync(
        s,
        {ScoreSection.annotations: value(ink(0.1))},
        () {},
        check: side.check,
      ),
      throwsA(isA<SyncCancelled>()),
    );
    expect(AppStorage.read('ink/${s.id}'), isNull);
  });

  test('a file on its way in is left out of a backup', () async {
    final s = await import(251);
    final coming = AppStorage.file('${s.file}.sync')..writeAsBytesSync(pdf(99));
    final backup = await Backups.create(full: true);
    coming.deleteSync();
    await Backups.restore(backup);
    expect(coming.existsSync(), isFalse);
  });

  test('a title edited while only markings come is kept', () async {
    final s = await import(251);
    await AppStorage.flush();
    final lib = Library.shared;
    await sync(
      s,
      {ScoreSection.annotations: value(ink(0.1))},
      () => lib.update(lib.byId(s.id).copyWith(title: 'Mine', tags: ['Solo'])),
    );
    final now = lib.byId(s.id);
    expect(now.title, 'Mine');
    expect(now.tags, ['Solo']);
    expect(now.annotated, isTrue);
    expect(now.editedAt(ScoreSection.annotations).toUtc(), at);
    expect(now.editedAt(ScoreSection.details).toUtc().isAfter(at), isTrue);
    expect(lib.scoreByUid('new'), isNotNull);
  });

  test('other scores marked meanwhile are dated, what came is not', () async {
    final s = await import(251);
    final other = await import(200);
    await AppStorage.flush();
    final lib = Library.shared;
    final before = lib.byId(other.id).editedAt(ScoreSection.annotations);
    await Future<void>.delayed(const Duration(milliseconds: 5));
    await sync(s, {
      ScoreSection.annotations: value(ink(0.1)),
    }, () => AppStorage.write('ink/${other.id}', ink(0.2)));
    DateTime dated(Score x) =>
        lib.byId(x.id).editedAt(ScoreSection.annotations);
    expect(dated(other).isAfter(before), isTrue);
    expect(dated(s).toUtc(), at);
  });

  /// Applies [ops], doing [meanwhile] once a file is looked for.
  Future<void> apply(
    List<SyncOp> ops,
    FutureOr<void> Function() meanwhile, {
    String? failsAt,
  }) async {
    final file = File('${tmp.path}/in.pdf')..writeAsBytesSync(pdf(99));
    var asked = false;
    await LocalApplier(
      files: (hash) {
        if (hash == failsAt) throw const FileSystemException('full');
        if (!asked) unawaited(Future.sync(meanwhile));
        asked = true;
        return file;
      },
      fingerprints: LocalSide().fingerprints,
    ).apply(SidePlan()..ops.addAll(ops));
    await AppStorage.flush();
  }

  PutScore put(
    String uid,
    Map<ScoreSection, SectionValue> parts, {
    bool isNew = false,
    String parent = '',
    List<int?>? order,
  }) => PutScore(
    SideScore(uid: uid, title: 'New', parent: parent, sections: parts),
    isNew: isNew,
    order: order,
  );

  SectionValue document() => value({'pages': 1, 'pdf': incoming.toJson()});

  test('a take recorded while a track comes is kept', () async {
    final s = await import(251);
    await apply(
      [
        put(s.uid, {
          ScoreSection.audio: value({
            'name': 'Track',
            'ms': 2,
            'file': FileRef(
              hash: incoming.hash,
              size: 2000,
              ext: 'm4a',
            ).toJson(),
          }),
        }),
      ],
      () {
        AppStorage.write('practice/${s.id}', {
          'takes': [
            {'name': 'Mine', 'path': 'audio/${s.id}/take_1.m4a', 'ms': 2400},
          ],
        });
      },
    );
    final doc = AppStorage.read('practice/${s.id}')!;
    expect(doc['takes'], hasLength(1));
    expect((doc['track']! as Map)['name'], 'Track');
  });

  test('a track that fails to come leaves the new pages whole', () async {
    final s = await import(251);
    AppStorage.file('audio/library/t.m4a')
      ..createSync(recursive: true)
      ..writeAsBytesSync([1, 2, 3]);
    AppStorage.write('practice/${s.id}', {
      'track': {
        'path': 'audio/library/t.m4a',
        'name': 't',
        'ms': 9,
        'cues': [
          {'page': 1, 'ms': 1000},
        ],
      },
    });
    await AppStorage.flush();
    await expectLater(
      apply(
        [
          put(
            s.uid,
            {
              ScoreSection.audio: value({
                'name': 'Track',
                'ms': 2,
                'file': const FileRef(
                  hash: 'bad',
                  size: 9,
                  ext: 'm4a',
                ).toJson(),
              }),
              ScoreSection.document: value({
                'pages': 4,
                'pdf': incoming.toJson(),
              }),
              ScoreSection.annotations: value(ink(0.1)),
            },
            order: [null, null, null, null],
          ),
        ],
        () {},
        failsAt: 'bad',
      ),
      throwsA(isA<FileSystemException>()),
    );
    final now = Library.shared.byId(s.id);
    expect(AppStorage.file(now.file!).readAsBytesSync(), pdf(99));
    expect((now.pages, now.annotated), (4, true));
    expect(now.editedAt(ScoreSection.document).toUtc(), at);
    final track = AppStorage.read('practice/${s.id}')!['track']! as Map;
    expect(track['name'], 't');
    expect(track['cues'], isEmpty);
  });

  test('page turns of a track left out go with the pages', () async {
    final s = await import(251);
    AppStorage.write('practice/${s.id}', {
      'track': {
        'path': 'audio/library/t.m4a',
        'name': 't',
        'ms': 9,
        'cues': [
          {'page': 1, 'ms': 1000},
        ],
      },
    });
    await AppStorage.flush();
    await apply([
      put(s.uid, {ScoreSection.document: document()}, order: [null]),
    ], () {});
    final track = AppStorage.read('practice/${s.id}')!['track']! as Map;
    expect(track['name'], 't');
    expect(track['cues'], isEmpty);
  });

  SectionValue pieceOf(Score book, int page) => value({
    'pages': 1,
    'item': {'parent': book.uid, 'from': page, 'to': page},
  });

  test('markings planned for pages rearranged since are planned again, also '
      'of a piece', () async {
    final lib = Library.shared;
    final book = await import(251);
    final piece = lib.addItem(book, title: 'A piece', from: 0, to: 0);
    final side = LocalSide();
    for (final s in [book, piece]) {
      await side.snapshot();
      AppStorage.file(book.file!).writeAsBytesSync(pdf(100 + s.id));
      Library.bumpRevision(book.id);
      lib.update(
        lib.byId(book.id).stamped([ScoreSection.document], DateTime.now()),
      );
      await expectLater(
        side.check(
          SidePlan()
            ..ops.add(
              put(s.uid, {
                ScoreSection.annotations: value(ink(0.1)),
              }, parent: s.parent),
            ),
        ),
        throwsA(isA<SyncConflict>()),
      );
    }
  });

  test('edits are held off only while the changes are written, and what was '
      'edited until then is planned again', () async {
    final s = await import(251);
    final side = LocalSide();
    await side.snapshot();
    final held = <bool>[];
    await expectLater(
      sync(
        s,
        {ScoreSection.annotations: value(ink(0.1))},
        () {},
        check: (plan) async {
          held.add(EditHold.on);
          await side.check(plan);
          // The snapshot is kept now.
          if (held.length == 1) AppStorage.write('ink/${s.id}', ink(0.2));
        },
      ),
      throwsA(isA<SyncConflict>()),
    );
    expect(held, [false, true]);
    expect(EditHold.on, isFalse);
    expect(AppStorage.read('ink/${s.id}'), ink(0.2));
  });

  test('received files are moved in, one that goes to two places is '
      'copied', () async {
    final a = await import(251);
    final b = await import(200);
    final staging = Staging('peer');
    addTearDown(staging.clear);
    final files = <String, File>{};
    for (final (hash, seed) in [('once', 99), ('twice', 98)]) {
      files[hash] = staging.fileFor(hash)!
        ..createSync(recursive: true)
        ..writeAsBytesSync(pdf(seed));
    }
    SectionValue shows(String hash) =>
        value({'pages': 1, 'pdf': FileRef(hash: hash, size: 2000).toJson()});
    await LocalApplier(
      files: (h) => files[h],
      fingerprints: LocalSide().fingerprints,
    ).apply(
      SidePlan()
        ..ops.addAll([
          put(a.uid, {ScoreSection.document: shows('once')}),
          put(b.uid, {ScoreSection.document: shows('twice')}),
          put('new', {ScoreSection.document: shows('twice')}, isNew: true),
        ]),
    );
    final lib = Library.shared;
    List<int> of(String uid) =>
        AppStorage.file(lib.scoreByUid(uid)!.file!).readAsBytesSync();
    expect(of(a.uid), pdf(99));
    expect(of(b.uid), pdf(98));
    expect(of('new'), pdf(98));
    expect(files['once']!.existsSync(), isFalse);
    expect(files['twice']!.existsSync(), isTrue);
  });

  test('a track that fails to come leaves the pieces with their '
      'book', () async {
    final lib = Library.shared;
    final book = await lib.importPdf(pdf(251), fileName: 'Book.pdf', pages: 4);
    final piece = lib.addItem(book, title: 'A piece', from: 3, to: 3);
    await expectLater(
      apply(
        [
          put(book.uid, {
            ScoreSection.document: document(),
            ScoreSection.audio: value({
              'name': 'Track',
              'ms': 2,
              'file': const FileRef(hash: 'bad', size: 9, ext: 'm4a').toJson(),
            }),
          }),
          put(piece.uid, {
            ScoreSection.document: pieceOf(book, 0),
          }, parent: book.uid),
        ],
        () {},
        failsAt: 'bad',
      ),
      throwsA(isA<FileSystemException>()),
    );
    expect(lib.byId(book.id).pages, 1);
    expect(lib.byId(piece.id).to, 0);
  });

  test('page turns follow a piece that starts later in its book', () async {
    final lib = Library.shared;
    final book = await lib.importPdf(pdf(251), fileName: 'Book.pdf', pages: 4);
    final piece = lib.addItem(book, title: 'A piece', from: 0, to: 2);
    AppStorage.write('practice/${piece.id}', {
      'cues': {
        'take:a': [
          for (final p in [1, 3]) {'page': p, 'ms': p * 1000},
        ],
      },
    });
    await AppStorage.flush();
    await apply([
      put(
        piece.uid,
        {
          ScoreSection.document: value({
            'pages': 2,
            'item': {'parent': book.uid, 'from': 1, 'to': 2},
          }),
        },
        order: [1, 2],
      ),
    ], () {});
    final cues = AppStorage.read('practice/${piece.id}')!['cues']! as Map;
    expect(cues['take:a'], [
      {'page': 2, 'ms': 3000},
    ]);
  });
}
