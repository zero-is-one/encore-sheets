import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:encore_sheets/core/library/library.dart';
import 'package:encore_sheets/core/library/library_import.dart';
import 'package:encore_sheets/core/models/score.dart';
import 'package:encore_sheets/core/models/score_section.dart';
import 'package:encore_sheets/core/models/setlist.dart';
import 'package:encore_sheets/core/storage/app_storage.dart';
import 'package:encore_sheets/core/storage/backup.dart';
import 'package:encore_sheets/features/sync/local/applier.dart';
import 'package:encore_sheets/features/sync/local/fingerprints.dart';
import 'package:encore_sheets/features/sync/local/local_side.dart';
import 'package:encore_sheets/features/sync/local/section_stamper.dart';
import 'package:encore_sheets/features/sync/model/snapshot.dart';
import 'package:encore_sheets/features/sync/model/sync_plan.dart';
import 'package:encore_sheets/features/sync/run/sync_peer.dart';
import 'package:flutter_test/flutter_test.dart';

/// What the user edits while a sync makes its changes.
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
                    'pdf': const FileRef(hash: 'new', size: 2000).toJson(),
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

  test('a score deleted while its markings come stays in the Trash', () async {
    final s = await import(251);
    final lib = Library.shared;
    await sync(s, {
      ScoreSection.annotations: value(ink(0.1)),
    }, () => lib.trashScores([s.id]));
    expect(lib.liveScore(s.id), isNull);
    expect(lib.trash.single.score.annotated, isTrue);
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
    Set<String> oldTurns = const {},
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
    ).apply(
      SidePlan()
        ..ops.addAll(ops)
        ..oldTurns.addAll(oldTurns),
    );
    await AppStorage.flush();
  }

  PutScore put(
    String uid,
    Map<ScoreSection, SectionValue> parts, {
    bool isNew = false,
    String parent = '',
  }) => PutScore(
    SideScore(uid: uid, title: 'New', parent: parent, sections: parts),
    isNew: isNew,
  );

  SectionValue document() => value({
    'pages': 1,
    'pdf': const FileRef(hash: 'new', size: 2000).toJson(),
  });

  test('a score deleted or erased before its turn stays so', () async {
    final lib = Library.shared;
    for (final erased in [false, true]) {
      final s = await import(251);
      final uid = 'new $erased';
      await apply(
        [
          put(uid, {ScoreSection.document: document()}, isNew: true),
          put(s.uid, {ScoreSection.annotations: value(ink(0.1))}),
          // A piece of it.
          put(
            'piece $erased',
            {
              ScoreSection.document: value({
                'pages': 1,
                'item': {'parent': s.uid, 'from': 0, 'to': 0},
              }),
            },
            isNew: true,
            parent: s.uid,
          ),
        ],
        () {
          lib.trashScores([s.id]);
          if (erased) lib.eraseFromTrash(s.id);
        },
      );
      expect(lib.liveScore(s.id), isNull, reason: '$erased');
      expect(lib.trash.any((t) => t.score.id == s.id), !erased);
      expect(lib.scoreByUid(uid), isNotNull);
      expect(lib.scoreByUid('piece $erased'), isNull);
    }
  });

  test('a take recorded while a track comes is kept', () async {
    final s = await import(251);
    await apply(
      [
        put(s.uid, {
          ScoreSection.audio: value({
            'name': 'Track',
            'ms': 2,
            'file': const FileRef(hash: 'new', size: 2000, ext: 'm4a').toJson(),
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

  test('a setlist changed or deleted meanwhile is left as it is', () async {
    final s = await import(251);
    final lib = Library.shared;
    for (final deleted in [false, true]) {
      final l = lib.saveSetlist(
        const Setlist(id: '', name: 'Gig', meta: '', scoreIds: []),
      );
      await Future<void>.delayed(const Duration(milliseconds: 5));
      await apply(
        [
          put('for $deleted', {ScoreSection.document: document()}, isNew: true),
          PutGroup(
            GroupKind.setlist,
            SideGroup(
              uid: l.uid,
              name: 'Theirs',
              at: at,
              data: const {'name': 'Theirs', 'entries': <Object?>[]},
            ),
            isNew: false,
          ),
        ],
        () {
          deleted
              ? lib.deleteSetlists([l.id])
              : lib.saveSetlist(l.copyWith(scoreIds: [s.id]));
        },
      );
      final now = lib.setlistByUid(l.uid);
      if (deleted) {
        expect(now, isNull);
      } else {
        expect(now!.name, 'Gig');
        expect(now.scoreIds, [s.id]);
      }
    }
  });

  test('details edited as other pages come are kept, what is on the pages '
      'goes', () async {
    final s = await import(251);
    AppStorage.write('practice/${s.id}', {'metronome': 80, 'tuner': 'A'});
    await AppStorage.flush();
    final lib = Library.shared;
    await apply(
      [
        put(s.uid, {
          ScoreSection.document: document(),
          ScoreSection.details: value({
            'title': 'Theirs',
            'composer': 'Bach',
            'marks': {
              'bookmarks': [
                {'title': 'Coda', 'page': 0},
              ],
            },
            'practice': {'metronome': 90, 'tuner': 'B'},
          }),
          ScoreSection.annotations: value(ink(0.1)),
          ScoreSection.groups: value({
            'libraries': ['theirs'],
          }),
        }),
      ],
      () {
        lib.update(lib.byId(s.id).copyWith(title: 'Mine', libraries: ['mine']));
        AppStorage.write('practice/${s.id}', {'metronome': 100, 'tuner': 'A'});
      },
    );
    final now = lib.byId(s.id);
    expect((now.title, now.composer), ('Mine', 'Bach'));
    expect(now.libraries, ['mine']);
    expect(now.annotated, isTrue);
    expect(now.editedAt(ScoreSection.document).toUtc(), at);
    expect(now.editedAt(ScoreSection.annotations).toUtc(), at);
    expect(now.editedAt(ScoreSection.details).toUtc().isAfter(at), isTrue);
    expect(AppStorage.read('marks/${s.id}')!['bookmarks'], hasLength(1));
    final practice = AppStorage.read('practice/${s.id}')!;
    expect((practice['metronome'], practice['tuner']), (100, 'B'));
  });

  test('pages rearranged as others come stay, with what is on them', () async {
    final s = await import(251);
    final lib = Library.shared;
    await AppStorage.flush();
    await apply(
      [
        put(s.uid, {
          ScoreSection.document: document(),
          ScoreSection.annotations: value(ink(0.1)),
        }),
        put(
          'piece',
          {
            ScoreSection.document: value({
              'pages': 1,
              'item': {'parent': s.uid, 'from': 0, 'to': 0},
            }),
          },
          isNew: true,
          parent: s.uid,
        ),
      ],
      () {
        AppStorage.file(s.file!).writeAsBytesSync(pdf(150));
        Library.bumpRevision(s.id);
        lib.update(
          lib.byId(s.id).stamped([ScoreSection.document], DateTime.now()),
        );
      },
    );
    expect(AppStorage.file(s.file!).readAsBytesSync(), pdf(150));
    expect(AppStorage.read('ink/${s.id}'), isNull);
    expect(lib.scoreByUid('piece'), isNull);
  });

  test('markings saved a moment before their turn, not dated yet, are '
      'kept', () async {
    final s = await import(251);
    await AppStorage.flush();
    // Saved by itself, as when the user stops drawing.
    final saved = Completer<void>();
    void landed(String name, Object? _) {
      if (name == 'ink/${s.id}' && !saved.isCompleted) saved.complete();
    }

    AppStorage.onSaved.add(landed);
    addTearDown(() => AppStorage.onSaved.remove(landed));
    final prints = _Waiting();
    await LocalApplier(
      files: (_) {
        if (prints.until == null) {
          AppStorage.write('ink/${s.id}', ink(0.2));
          prints.until = saved.future;
        }
        return File('${tmp.path}/in.pdf')..writeAsBytesSync(pdf(99));
      },
      fingerprints: prints,
    ).apply(
      SidePlan()
        ..ops.addAll([
          put('new', {ScoreSection.document: document()}, isNew: true),
          put(s.uid, {ScoreSection.annotations: value(ink(0.1))}),
        ]),
    );
    expect(saved.isCompleted, isTrue);
    expect(AppStorage.read('ink/${s.id}'), ink(0.2));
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
          put(s.uid, {
            ScoreSection.audio: value({
              'name': 'Track',
              'ms': 2,
              'file': const FileRef(hash: 'bad', size: 9, ext: 'm4a').toJson(),
            }),
            ScoreSection.document: value({
              'pages': 4,
              'pdf': const FileRef(hash: 'new', size: 2000).toJson(),
            }),
            ScoreSection.annotations: value(ink(0.1)),
          }),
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
    await apply(
      [
        put(s.uid, {ScoreSection.document: document()}),
      ],
      () {},
      oldTurns: {s.uid},
    );
    final track = AppStorage.read('practice/${s.id}')!['track']! as Map;
    expect(track['name'], 't');
    expect(track['cues'], isEmpty);
  });

  test('a score edited before it is deleted by the sync stays, with its '
      'pieces', () async {
    final lib = Library.shared;
    for (final (i, edit) in <void Function(Score, Score)>[
      (book, piece) {},
      (book, piece) => lib.update(book.copyWith(title: 'Mine')),
      (book, piece) => AppStorage.write('ink/${piece.id}', ink(0.2)),
      (book, piece) => lib.addItem(book, title: 'Another', from: 0, to: 0),
    ].indexed) {
      final book = await import(251 - i);
      final piece = lib.addItem(book, title: 'A piece', from: 0, to: 0);
      await AppStorage.flush();
      await Future<void>.delayed(const Duration(milliseconds: 5));
      await apply([
        put('for $i', {ScoreSection.document: document()}, isNew: true),
        TrashScore(uid: piece.uid, title: '', at: at),
        TrashScore(uid: book.uid, title: '', at: at),
      ], () => edit(lib.byId(book.id), piece));
      expect(lib.liveScore(book.id) != null, i > 0, reason: '$i');
      expect(lib.liveScore(piece.id) != null, i > 0, reason: '$i');
    }
  });

  SectionValue pieceOf(Score book, int page) => value({
    'pages': 1,
    'item': {'parent': book.uid, 'from': page, 'to': page},
  });

  test('a book keeps its pages when a piece of it is made or edited as '
      'others come', () async {
    final lib = Library.shared;
    for (final edited in [false, true]) {
      final book = await lib.importPdf(
        pdf(edited ? 251 : 200),
        fileName: 'Book $edited.pdf',
        pages: 4,
      );
      final was = AppStorage.file(book.file!).readAsBytesSync();
      final piece = lib.addItem(book, title: 'A piece', from: 3, to: 3);
      await AppStorage.flush();
      await apply(
        [
          put(book.uid, {ScoreSection.document: document()}),
          if (edited)
            TrashScore(uid: piece.uid, title: '', at: at)
          else
            put(piece.uid, {
              ScoreSection.document: pieceOf(book, 0),
            }, parent: book.uid),
        ],
        () => edited
            ? AppStorage.write('ink/${piece.id}', ink(0.2))
            : lib.addItem(book, title: 'Another', from: 3, to: 3),
      );
      expect(AppStorage.file(book.file!).readAsBytesSync(), was);
      expect(
        Directory(AppStorage.file('scores').path)
            .listSync()
            .where((f) => f.path.endsWith('.sync')),
        isEmpty,
      );
      expect(lib.byId(book.id).pages, 4);
      expect(lib.liveScore(piece.id)?.from, 3);
    }
  });

  test('a piece whose page went goes to the Trash, also edited just '
      'before', () async {
    final lib = Library.shared;
    final book = await lib.importPdf(pdf(251), fileName: 'Book.pdf', pages: 4);
    final piece = lib.addItem(book, title: 'A piece', from: 3, to: 3);
    await AppStorage.flush();
    final file = File('${tmp.path}/in.pdf')..writeAsBytesSync(pdf(99));
    await LocalApplier(
      files: (hash) {
        // Looked for once the book has its pages.
        if (hash == 'later') {
          lib.update(lib.byId(piece.id).copyWith(title: 'Mine'));
        }
        return file;
      },
      fingerprints: LocalSide().fingerprints,
    ).apply(
      SidePlan()
        ..ops.addAll([
          put(book.uid, {ScoreSection.document: document()}),
          put('later', {
            ScoreSection.document: value({
              'pages': 1,
              'pdf': const FileRef(hash: 'later', size: 2000).toJson(),
            }),
          }, isNew: true),
          TrashScore(uid: piece.uid, title: '', at: at),
        ]),
    );
    expect(lib.byId(book.id).pages, 1);
    expect(lib.liveScore(piece.id), isNull);
    expect(lib.trash.single.score.title, 'Mine');
  });

  test('markings for pages rearranged meanwhile stay out, also of a '
      'piece', () async {
    final lib = Library.shared;
    final book = await import(251);
    final piece = lib.addItem(book, title: 'A piece', from: 0, to: 0);
    final side = LocalSide();
    void rearrange() {
      AppStorage.file(book.file!).writeAsBytesSync(pdf(150));
      Library.bumpRevision(book.id);
      lib.update(
        lib.byId(book.id).stamped([ScoreSection.document], DateTime.now()),
      );
    }

    for (final s in [book, piece]) {
      await side.snapshot();
      final marks = put(s.uid, {
        ScoreSection.annotations: value(ink(0.1)),
      }, parent: s.parent);
      await apply([
        put('for ${s.id}', {ScoreSection.document: document()}, isNew: true),
        marks,
      ], rearrange);
      expect(AppStorage.read('ink/${s.id}'), isNull);
      await expectLater(
        side.check(SidePlan()..ops.add(marks)),
        throwsA(isA<SyncConflict>()),
      );
    }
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

  test('a track chosen while another comes is kept', () async {
    final s = await import(251);
    final mine = {'path': 'audio/library/m.m4a', 'name': 'Mine', 'ms': 9};
    await AppStorage.flush();
    await apply([
      put(s.uid, {
        ScoreSection.audio: value({
          'name': 'Theirs',
          'ms': 2,
          'file': const FileRef(hash: 'new', size: 2000, ext: 'm4a').toJson(),
        }),
      }),
    ], () => AppStorage.write('practice/${s.id}', {'track': mine}));
    expect(AppStorage.read('practice/${s.id}')!['track'], mine);
    expect(
      Library.shared
          .byId(s.id)
          .editedAt(ScoreSection.audio)
          .toUtc()
          .isAfter(at),
      isTrue,
    );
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
      put(piece.uid, {
        ScoreSection.document: value({
          'pages': 2,
          'item': {'parent': book.uid, 'from': 1, 'to': 2},
        }),
      }),
    ], () {});
    final cues = AppStorage.read('practice/${piece.id}')!['cues']! as Map;
    expect(cues['take:a'], [
      {'page': 2, 'ms': 3000},
    ]);
  });
}

/// Has the changes wait for [until] once that is set.
class _Waiting implements Fingerprints {
  final _all = Fingerprints.load();
  Future<void>? until;

  @override
  Future<FileRef?> of(String relative) async {
    await until;
    return _all.of(relative);
  }

  @override
  void record(String relative, String hash) => _all.record(relative, hash);

  @override
  Future<void> save() => _all.save();

  @override
  Map<String, Object?> toJson() => _all.toJson();
}
