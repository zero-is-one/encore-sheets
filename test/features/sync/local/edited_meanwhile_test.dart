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
  Future<void> apply(List<SyncOp> ops, void Function() meanwhile) async {
    final file = File('${tmp.path}/in.pdf')..writeAsBytesSync(pdf(99));
    var asked = false;
    await LocalApplier(
      files: (_) {
        if (!asked) meanwhile();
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
}
