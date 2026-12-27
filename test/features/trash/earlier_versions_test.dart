import 'dart:io';
import 'dart:typed_data';

import 'package:encore_sheets/core/library/earlier_versions.dart';
import 'package:encore_sheets/core/library/library.dart';
import 'package:encore_sheets/core/library/library_import.dart';
import 'package:encore_sheets/core/library/pdf_sources.dart';
import 'package:encore_sheets/core/models/score.dart';
import 'package:encore_sheets/core/storage/app_storage.dart';
import 'package:encore_sheets/core/storage/save_trouble.dart';
import 'package:encore_sheets/features/pages/page_editor_actions.dart';
import 'package:encore_sheets/features/pages/page_editor_model.dart';
import 'package:encore_sheets/features/reader/annotation/ink/ink_model.dart';
import 'package:encore_sheets/features/reader/annotation/layers/score_layers.dart';
import 'package:encore_sheets/features/reader/marks/score_marks.dart';
import 'package:encore_sheets/features/reader/practice/practice_cues.dart';
import 'package:encore_sheets/features/reader/practice/practice_tools.dart';
import 'package:encore_sheets/features/reader/score_details/file/replace_pdf.dart';
import 'package:encore_sheets/features/sync/engine/planner.dart';
import 'package:encore_sheets/features/sync/local/applier.dart';
import 'package:encore_sheets/features/sync/local/local_side.dart';
import 'package:encore_sheets/features/sync/local/section_stamper.dart';
import 'package:encore_sheets/features/sync/model/sync_options.dart';
import 'package:encore_sheets/features/trash/earlier_version_actions.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pdfrx/pdfrx.dart';

import '../../helpers/slow_disk.dart';

void main() {
  late Directory tmp;
  late Uint8List pdf;
  late int pages;
  final versions = EarlierVersions.shared;

  Future<void> openIn(String name) async {
    await AppStorage.flush();
    await Library.close();
    AppStorage.reset();
    ScoreInk.clearCache();
    ScoreMarks.clearCache();
    await AppStorage.init(
      dir: Directory('${tmp.path}/$name')..createSync(recursive: true),
    );
    await Library.load();
    SectionStamper.install();
  }

  setUpAll(() async {
    await pdfrxInitialize();
    pdf = File('assets/test_scores/minuet_in_g.pdf').readAsBytesSync();
    final doc = await PdfDocument.openData(pdf);
    pages = doc.pages.length;
    await doc.dispose();
  });

  setUp(() async {
    tmp = Directory.systemTemp.createTempSync('encore-versions-');
    SharedLayers.reset();
    await openIn('a');
  });

  tearDown(() async {
    await AppStorage.flush();
    await Library.close();
    AppStorage.reset();
    await versions.load();
    SharedLayers.reset();
    ScoreInk.clearCache();
    ScoreMarks.clearCache();
    tmp.deleteSync(recursive: true);
  });

  InkItem stroke([int layer = 0]) => InkItem(
    layer: layer,
    kind: InkKind.pen,
    color: const Color(0xFF000000),
    width: 1,
    points: const [Offset(0.1, 0.1), Offset(0.2, 0.2)],
  );

  /// A score with ink, a button, a link and a bookmark on its last page.
  Future<Score> import() async {
    final s = await Library.shared.importPdf(
      pdf,
      fileName: 'Minuet - Bach.pdf',
    );
    expect(s.pages, pages);
    expect(pages, greaterThan(1));
    final last = pages - 1;
    ScoreInk.of(s.id).add(last, stroke());
    ScoreMarks.of(s.id)
      ..bookmarks.add(
        Bookmark(title: 'Coda', start: last, color: const Color(0xFFFFFFFF)),
      )
      ..links.add(
        JumpLink(label: '1', from: 0, at: const Offset(0.5, 0.5), to: last),
      )
      ..buttons.add(
        PageButton(
          page: last,
          at: const Offset(0.5, 0.5),
          label: 'Tempo',
          action: ButtonAction.tempo,
          value: '90',
        ),
      )
      ..changed();
    return Library.shared.byId(s.id);
  }

  test("audio's page turns follow a page edit, and its undo", () async {
    for (final open in [true, false]) {
      final s = await import();
      const key = 'lib:7';
      AppStorage.write('practice/${s.id}', {
        'cues': {
          key: [
            {'page': 1, 'ms': 0},
            {'page': pages, 'ms': 60000},
          ],
        },
      });
      final tools = open ? PracticeTools(scoreId: s.id) : null;
      List<Object?> cues() => [
        for (final c in (PracticeCues.toJson(s.id)[key] as List?) ?? const [])
          ((c as Map)['page'], c['ms']),
      ];
      // The last page to the front.
      final before = await rewritePages(s, [
        (source: 'self', page: pages, quarterTurns: 0),
        for (var p = 1; p < pages; p++)
          (source: 'self', page: p, quarterTurns: 0),
      ]);
      expect(cues(), [(2, 0), (1, 60000)]);
      await undoToEarlierVersion(before);
      expect(cues(), [(1, 0), (pages, 60000)]);
      tools?.dispose();
    }
  });

  /// Deletes the last page in the page editor, and saves.
  Future<EarlierVersion> cut(Score s) {
    final n = Library.shared.byId(s.id).pages;
    final model = PageEditorModel(pageCount: n, scoreTitle: s.title)
      ..toggle(n)
      ..deleteSelected();
    return savePageEdits(s, model, {});
  }

  test('page turns learnt since a page edit stay with the version they were '
      'learnt on', () async {
    for (final had in [true, false]) {
      final s = await import();
      void learnt(Map<String, List<int>> turns) =>
          AppStorage.write('practice/${s.id}', {
            'cues': {
              for (final MapEntry(:key, value: [page, ms]) in turns.entries)
                key: [
                  {'page': page, 'ms': ms},
                ],
            },
          });
      if (had) {
        learnt({
          'lib:7': [1, 500],
        });
      }
      final was = PracticeCues.toJson(s.id);
      await cut(s);
      // A track linked since.
      learnt({
        if (had) 'lib:7': [1, 500],
        'lib:8': [1, 900],
      });
      final since = PracticeCues.toJson(s.id);
      await restoreEarlierVersion(versions.all.single);
      expect(PracticeCues.toJson(s.id), was);
      await restoreEarlierVersion(versions.all.single);
      expect(PracticeCues.toJson(s.id), since);
      versions.clear();
    }
  });

  test(
    'page turns of a synced track not opened by then go back to it',
    () async {
      final s = await import();
      const turns = [
        {'page': 1, 'ms': 500},
      ];
      AppStorage.file('audio/${s.id}/track.m4a')
        ..createSync(recursive: true)
        ..writeAsBytesSync([0]);
      AppStorage.write('practice/${s.id}', {
        'track': {
          'path': 'audio/${s.id}/track.m4a',
          'name': 'Track',
          'ms': 1000,
          'cues': turns,
        },
      });
      await cut(s);
      final v = versions.all.single;
      expect((await versions.read(v)).marks['audioCues'], {'track': turns});
      // Another is the first one by then.
      final t = PracticeTools(scoreId: s.id);
      addTearDown(t.dispose);
      final key = t.audio.sources.single.key;
      t.audio.setCues(const {});
      t.metronome.setBpm(77);
      final doc = AppStorage.read('practice/${s.id}')!;
      AppStorage.write('practice/${s.id}', {
        ...doc,
        'track': {...doc['track']! as Map, 'path': 'audio/library/other.m4a'},
      });
      await restoreEarlierVersion(v);
      expect(t.audio.cuesFor(key).single.at, const Duration(milliseconds: 500));
    },
  );

  Uint8List onDisk(Score s) =>
      File(Library.pathOf(Library.shared.byId(s.id))!).readAsBytesSync();

  void whole(Score s) {
    final last = pages - 1;
    expect(Library.shared.byId(s.id).pages, pages);
    expect(onDisk(s), pdf);
    expect(ScoreInk.of(s.id).on(last), hasLength(1));
    final m = ScoreMarks.of(s.id);
    expect(m.bookmarks.single.start, last);
    expect(m.links.single.to, last);
    expect(m.buttons.single.page, last);
  }

  List<File> kept() => [
    for (final e in Directory(
      '${AppStorage.root!.parent.path}/earlier-versions',
    ).listSync())
      if (e is File) e,
  ];

  test('an edit keeps the version before it; restoring swaps them, and '
      'restoring again swaps them back', () async {
    final s = await import();
    await cut(s);
    expect(Library.shared.byId(s.id).pages, pages - 1);
    expect(ScoreMarks.of(s.id).bookmarks, isEmpty);
    final before = versions.all.single;
    expect((before.title, before.pages, before.uid), ('Minuet', pages, s.uid));
    final edited = onDisk(s);

    // A marking made since goes with the version it's on.
    ScoreInk.of(s.id).add(0, stroke());
    expect(await restoreEarlierVersion(before), isTrue);
    whole(s);
    expect(ScoreInk.of(s.id).on(0), isEmpty);
    final replaced = versions.all.single;
    expect(replaced.pages, pages - 1);

    expect(await restoreEarlierVersion(replaced), isTrue);
    expect(onDisk(s), edited);
    expect(ScoreInk.of(s.id).on(0), hasLength(1));
    expect(ScoreMarks.of(s.id).bookmarks, isEmpty);
    expect(versions.all.single.pages, pages);
  });

  test('Undo puts the score back and leaves no version', () async {
    final s = await import();
    final before = await cut(s);
    await undoToEarlierVersion(before);
    whole(s);
    expect(versions.all, isEmpty);
    expect(kept(), isEmpty);
  });

  test('Undo and Restore let go of a version only once what it held is '
      'saved', () async {
    final s = await import();
    final undone = await cut(s);
    final unsaved = <String>{};
    void look() => unsaved.addAll(AppStorage.unsaved);
    versions.addListener(look);
    addTearDown(() => versions.removeListener(look));
    await undoToEarlierVersion(undone);
    expect(versions.all, isEmpty);
    expect(unsaved, isEmpty);
    versions.removeListener(look);

    final kept = await cut(s);
    SaveTrouble.shared.failed(
      'test',
      'saving ink',
      const FileSystemException('full'),
      null,
      () async {},
    );
    await undoToEarlierVersion(kept);
    whole(s);
    expect(versions.all.single.id, kept.id);
    await restoreEarlierVersion(kept);
    expect([for (final v in versions.all) v.id], contains(kept.id));
    SaveTrouble.shared.saved('test');
  });

  test('a score in the Trash keeps its pages until it is recovered', () async {
    final s = await import();
    final picks = [(source: 'self', page: pages, quarterTurns: 0)];
    final before = await rewritePages(s, picks);
    Library.shared.trashScores([s.id]);
    await expectLater(rewritePages(s, picks), throwsStateError);
    expect(versions.all, [before]);
    // Undo says it can't, and the version stays.
    expect(await undoToEarlierVersion(before), isFalse);
    expect(versions.all, [before]);
    Library.shared.recover(s.id);
    expect(await undoToEarlierVersion(before), isTrue);
    expect(Library.shared.byId(s.id).pages, pages);
  });

  test('a page edit that can’t be written leaves no version, and the older '
      'ones stay', () async {
    final s = await import();
    final picks = [(source: 'self', page: 1, quarterTurns: 0)];
    for (var i = 0; i < EarlierVersions.maxPerScore; i++) {
      await versions.keep(s, ink: const {}, marks: const {}, pdf: pdf);
    }
    final kept = [...versions.all];
    // In the way of the new file.
    Directory('${AppStorage.file('scores/${s.id}.pdf').path}.new.tmp')
        .createSync();
    for (final settle in const [Duration.zero, Duration(seconds: 11)]) {
      await expectLater(
        rewritePages(s, picks, settle: settle),
        throwsA(isA<FileSystemException>()),
      );
      expect(versions.all, kept);
    }
  });

  test('nor when it fails long after Undo would be gone', () async {
    final s = await import();
    for (var i = 0; i < EarlierVersions.maxPerScore; i++) {
      await versions.keep(s, ink: const {}, marks: const {}, pdf: pdf);
    }
    final kept = [...versions.all];
    final disk = SlowDisk('${s.id}.pdf');
    final writing = expectLater(
      disk.run(
        () => rewritePages(s, [
          (source: 'self', page: 1, quarterTurns: 0),
        ], settle: const Duration(milliseconds: 1)),
      ),
      throwsA(isA<FileSystemException>()),
    );
    await disk.reached;
    await Future<void>.delayed(const Duration(milliseconds: 100));
    // Another score's is over the limits meanwhile.
    versions.trim();
    disk.fail();
    await writing;
    expect(versions.all, kept);
  });

  test('a score deleted while its PDF is written keeps the one it '
      'had', () async {
    final other = await newPdf(
      File('assets/test_scores/minuet_in_g.pdf').readAsBytesSync(),
      const PdfSource.file('other.pdf'),
    );
    for (final change in <Future<void> Function(Score, EarlierVersion)>[
      (s, v) => undoToEarlierVersion(v),
      (s, v) => restoreEarlierVersion(v),
      (s, v) => replaceScorePdf(s, other),
      (s, v) => rewritePages(s, [
        for (final p in [1, 1, 1]) (source: 'self', page: p, quarterTurns: 0),
      ]),
    ]) {
      final s = await import();
      final before = await cut(s);
      final was = onDisk(s);
      final kept = [...versions.all];
      final disk = SlowDisk('${s.id}.pdf.new.tmp');
      final writing = expectLater(
        disk.run(() => change(Library.shared.byId(s.id), before)),
        throwsA(isA<StateError>()),
      );
      await disk.reached;
      Library.shared.trashScores([s.id]);
      disk.go();
      await writing;
      Library.shared.recover(s.id);
      expect(onDisk(s), was);
      expect(Library.shared.byId(s.id).pages, pages - 1);
      expect(versions.all, kept);
    }
  });

  test('Undo does not lose an older version to the limit', () async {
    final s = await import();
    for (var i = 0; i < EarlierVersions.maxPerScore; i++) {
      await keepEarlierVersion(s);
    }
    final ids = [for (final v in versions.all) v.id];
    await undoToEarlierVersion(await cut(s));
    expect([for (final v in versions.all) v.id], ids);
  });

  test('a version opens as a separate score, the first left alone', () async {
    final s = await import();
    Library.shared.update(
      s.copyWith(
        categories: {
          'mood': ['Calm'],
        },
        rating: 4,
        difficulty: 2,
        keySignature: 'G',
        seconds: 90,
      ),
    );
    final before = await cut(s);
    final edited = onDisk(s);
    final made = await earlierVersionAsScore(before, title: 'Minuet (earlier)');
    expect(made.id, isNot(s.id));
    expect(made.uid, isNot(s.uid));
    expect((made.title, made.composer), ('Minuet (earlier)', 'Bach'));
    expect(made.valuesIn('mood'), ['Calm']);
    expect(
      (made.rating, made.difficulty, made.keySignature, made.seconds),
      (4, 2, 'G', 90),
    );
    whole(made);
    expect(onDisk(s), edited);
    expect(ScoreMarks.of(s.id).bookmarks, isEmpty);
    expect(versions.all.single.id, before.id);
  });

  test('a separate score of a deleted one is in no deleted library', () async {
    final library = Library.shared;
    final band = library.addLibrary('Band');
    final trio = library.addLibrary('Trio');
    final s = await import();
    library.setScoresInLibrary([s.id], band.uid, on: true);
    final before = await cut(s);
    library
      ..trashScores([s.id])
      ..deleteLibrary(trio.uid);
    var made = await earlierVersionAsScore(before, title: 'Two');
    expect(made.libraries, [band.uid]);
    // None left: where new scores go.
    library
      ..addLibrary('Choir')
      ..deleteLibrary(band.uid);
    made = await earlierVersionAsScore(before, title: 'Three');
    expect(made.libraries, [library.current]);
  });

  test('pages extracted keep the category values', () async {
    final s = await import();
    Library.shared.update(
      s.copyWith(
        categories: {
          'mood': ['Calm'],
        },
      ),
    );
    final model = PageEditorModel(pageCount: pages, scoreTitle: s.title)
      ..toggle(1);
    final made = await extractPages(
      Library.shared.byId(s.id),
      model,
      {},
      Library.revisionOf(s.id),
      const {},
    );
    expect(Library.shared.byId(made.id).valuesIn('mood'), ['Calm']);
  });

  test("a piece made from a bookmark goes and comes back with its book's "
      'pages; a separate score makes no pieces', () async {
    final s = await import();
    ScoreMarks.of(s.id)
      ..bookmarks.single.ownItem = true
      ..changed();
    final item = Library.shared.itemsOf(s).single;
    final before = await cut(s);
    expect(Library.shared.isTrashed(item.id), isTrue);
    final made = await earlierVersionAsScore(before, title: 'Other');
    expect(Library.shared.itemsOf(made), isEmpty);
    await restoreEarlierVersion(before);
    expect(Library.shared.itemsOf(s).single.uid, item.uid);
    expect(Library.shared.isTrashed(item.id), isFalse);
  });

  test(
    'a piece with nothing on it takes the shape of its pages of before',
    () async {
      final s = await import();
      ScoreMarks.of(s.id)
        ..bookmarks.single.ownItem = true
        ..changed();
      final item = Library.shared.itemsOf(s).single;
      final before = await rewritePages(s, [
        for (var p = 1; p <= pages; p++)
          (source: 'self', page: p, quarterTurns: 1),
      ]);
      for (final back in [undoToEarlierVersion, restoreEarlierVersion]) {
        // As the reader leaves it, open on the turned pages.
        ScoreInk.of(item.id).aspectOf = (_) => 1.4;
        final v = back == undoToEarlierVersion
            ? before
            : await keepEarlierVersion(s);
        expect(await back(v), isTrue);
        expect(ScoreInk.of(item.id).aspectOf, isNull);
      }
    },
  );

  test('a practice note still being typed stays on its page', () async {
    for (final back in [undoToEarlierVersion, restoreEarlierVersion]) {
      final s = await import();
      ScoreMarks.of(s.id)
        ..bookmarks.single.ownItem = true
        ..changed();
      final item = Library.shared.itemsOf(s).single;
      final [book, piece] = [
        for (final id in [s.id, item.id])
          ScoreMarks.of(id)
            ..noteDraft = 'Slower'
            ..draftPage = 0,
      ];
      // The last page to the front, and the first one twice.
      final before = await rewritePages(s, [
        (source: 'self', page: pages, quarterTurns: 0),
        for (var p = 1; p < pages; p++)
          (source: 'self', page: p, quarterTurns: 0),
        (source: 'self', page: 1, quarterTurns: 0),
      ]);
      expect(book.draftPage, 1);
      expect(piece.draftPage, 0);
      expect(await back(before), isTrue);
      expect((book.noteDraft, book.draftPage), ('Slower', 0));
      expect((piece.noteDraft, piece.draftPage), ('Slower', 0));

      // On a page the version before doesn't have, it's about the score.
      final again = await rewritePages(s, [
        for (var p = 1; p <= pages; p++)
          (source: 'self', page: p, quarterTurns: 0),
        (source: 'self', page: 1, quarterTurns: 0),
      ]);
      book.draftPage = pages;
      expect(await back(again), isTrue);
      expect((book.noteDraft, book.draftPage), ('Slower', null));
      versions.clear();
    }
  });

  test('ink on a layer deleted since still shows', () async {
    final s = await import();
    final layer = AnnotationLayer('Teacher');
    SharedLayers.all.add(layer);
    ScoreInk.of(s.id).add(0, stroke(layer.id));
    final before = await cut(s);
    SharedLayers.all.remove(layer);
    await restoreEarlierVersion(before);
    final ink = ScoreInk.of(s.id);
    expect(ink.ownLayers.single.name, 'Teacher');
    expect(ink.showsLayer(ink.on(0).single.layer), isTrue);
  });

  test('the oldest one kept can be restored', () async {
    final s = await import();
    for (var i = 0; i < EarlierVersions.maxPerScore; i++) {
      await keepEarlierVersion(s);
    }
    expect(await restoreEarlierVersion(versions.all.last), isTrue);
    expect(versions.all, hasLength(EarlierVersions.maxPerScore));
  });

  test('keeps the newest few of each score, and within the room for all '
      "each score's newest", () async {
    final a = await import();
    final b = await import();
    final first = await keepEarlierVersion(b);
    for (var i = 0; i < EarlierVersions.maxPerScore + 2; i++) {
      await keepEarlierVersion(a);
    }
    List<EarlierVersion> of(Score s) => [
      for (final v in versions.all)
        if (v.uid == s.uid) v,
    ];
    expect(of(a), hasLength(EarlierVersions.maxPerScore));
    expect(of(b).single.id, first.id);
    expect(kept(), hasLength((EarlierVersions.maxPerScore + 1) * 3));

    final newest = of(a).first.id;
    versions.trim(bytes: 1);
    expect(of(a).single.id, newest);
    expect(of(b).single.id, first.id);
  });

  test('they outlast a restart, stay out of the library folder, and go '
      'after 30 days', () async {
    final s = await import();
    final before = await cut(s);
    for (final f in kept()) {
      expect(f.absolute.path, isNot(startsWith(AppStorage.root!.path)));
    }
    await openIn('a');
    expect(versions.all.single.id, before.id);

    final info = kept().singleWhere(
      (f) => f.path.endsWith('${before.id}.json'),
    );
    final old = before.changedAt.subtract(
      const Duration(days: Library.keepDays + 1),
    );
    info.writeAsStringSync(
      info.readAsStringSync().replaceFirst(
        before.changedAt.toIso8601String(),
        old.toIso8601String(),
      ),
    );
    // Older than its score: the clock was behind when it was kept.
    await openIn('a');
    final since = versions.all.single.keptSince;
    expect(DateTime.now().difference(since).inHours, 0);
    await openIn('a');
    expect(versions.all.single.keptSince, since);

    final j = Library.shared.toJson();
    ((j['scores']! as List).single as Map)['addedAt'] = old
        .subtract(const Duration(days: 1))
        .toIso8601String();
    await Library.replaceWith(Library.fromJson(j));
    info.writeAsStringSync(
      info.readAsStringSync().replaceFirst(
        since.toIso8601String(),
        old.toIso8601String(),
      ),
    );
    await openIn('a');
    expect(versions.all, isEmpty);
    expect(kept(), isEmpty);
  });

  test('the library opens when an earlier version’s date can’t be '
      'saved', () async {
    final before = await cut(await import());
    final info = kept().singleWhere(
      (f) => f.path.endsWith('${before.id}.json'),
    );
    final old = before.changedAt.subtract(
      const Duration(days: Library.keepDays + 1),
    );
    // Kept while the clock was behind.
    final json = info.readAsStringSync().replaceFirst(
      before.changedAt.toIso8601String(),
      old.toIso8601String(),
    );
    info.writeAsStringSync(json);
    Future<void> lock(bool on) => Platform.isWindows
        ? Process.run('attrib', [on ? '+R' : '-R', info.path])
        : Process.run('chmod', [on ? '400' : '600', info.path]);
    await lock(true);
    addTearDown(() => lock(false));
    await openIn('a');
    expect(Library.shared.scores, hasLength(1));
    expect(versions.all.single.id, before.id);
    await lock(false);
    // Saved the next time.
    await openIn('a');
    expect(info.readAsStringSync(), isNot(json));
    expect(kept().where((f) => f.path.endsWith('.tmp')), isEmpty);
  });

  test("a deleted score's versions wait for it, and are erased with "
      'it', () async {
    final s = await import();
    final before = await cut(s);
    Library.shared.trashScores([s.id]);
    expect(versions.all, hasLength(1));
    expect(await restoreEarlierVersion(before), isFalse);
    Library.shared.recover(s.id);
    expect(await restoreEarlierVersion(before), isTrue);
    whole(s);
    Library.shared
      ..trashScores([s.id])
      ..emptyTrash();
    expect(versions.all, isEmpty);
  });

  test('a page change that arrives by sync keeps the version here', () async {
    Future<int> take(LocalSide from) async {
      final theirs = await from.snapshot();
      final files = {
        for (final f in theirs.files.values) f.hash: from.file(f.hash)!,
      };
      await openIn('b');
      final here = LocalSide();
      final plan = Planner(
        await here.snapshot(),
        theirs,
        const SyncOptions(direction: SyncDirection.toThis),
      ).run();
      return LocalApplier(
        files: (h) => files[h],
        fingerprints: here.fingerprints,
      ).apply(plan.here);
    }

    final s = await import();
    await AppStorage.flush();
    expect(await take(LocalSide()), 1);
    expect(versions.all, isEmpty, reason: 'new here: nothing was replaced');
    final mine = Library.shared.scoreByUid(s.uid)!;
    whole(mine);

    await openIn('a');
    await cut(s);
    await AppStorage.flush();
    expect(await take(LocalSide()), 1);
    expect(Library.shared.byId(mine.id).pages, pages - 1);
    final before = versions.all.single;
    expect((before.uid, before.pages), (s.uid, pages));
    expect(await restoreEarlierVersion(before), isTrue);
    whole(mine);
  });
}
