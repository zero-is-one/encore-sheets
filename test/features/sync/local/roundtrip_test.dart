import 'dart:io';
import 'dart:typed_data';

import 'package:encore_sheets/core/library/library.dart';
import 'package:encore_sheets/core/library/library_import.dart';
import 'package:encore_sheets/core/models/music_library.dart';
import 'package:encore_sheets/core/models/score.dart';
import 'package:encore_sheets/core/models/score_section.dart';
import 'package:encore_sheets/core/models/setlist.dart';
import 'package:encore_sheets/core/models/setlist_folders.dart';
import 'package:encore_sheets/core/storage/app_storage.dart';
import 'package:encore_sheets/features/reader/annotation/ink/ink_model.dart';
import 'package:encore_sheets/features/reader/annotation/layers/score_layers.dart';
import 'package:encore_sheets/features/reader/marks/button_score.dart';
import 'package:encore_sheets/features/reader/marks/score_marks.dart';
import 'package:encore_sheets/features/reader/settings/prefs_store.dart';
import 'package:encore_sheets/features/sync/engine/planner.dart';
import 'package:encore_sheets/features/sync/engine/planner_options.dart';
import 'package:encore_sheets/features/sync/local/applier.dart';
import 'package:encore_sheets/features/sync/local/local_side.dart';
import 'package:encore_sheets/features/sync/local/section_stamper.dart';
import 'package:encore_sheets/features/sync/model/snapshot.dart';
import 'package:encore_sheets/features/sync/model/sync_options.dart';
import 'package:encore_sheets/features/sync/model/sync_plan.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

/// Two libraries in two folders, one at a time as [Library.shared].
Future<void> useFolder(Directory dir) async {
  AppStorage.reset();
  await AppStorage.init(dir: dir);
  await Library.load();
}

void main() {
  late Directory tmp;

  setUp(() {
    tmp = Directory.systemTemp.createTempSync('encore-sync-');
    SectionStamper.install();
  });

  tearDown(() async {
    await AppStorage.flush();
    await Library.close();
    AppStorage.reset();
    tmp.deleteSync(recursive: true);
  });

  test('a library read on one device lands whole on another', () async {
    final a = Directory('${tmp.path}/a')..createSync();
    final b = Directory('${tmp.path}/b')..createSync();

    // Device A: a score with a PDF, marks and ink, in a setlist with a
    // score B won't get (it has no PDF).
    await useFolder(a);
    final s = await Library.shared.importPdf(
      Uint8List.fromList(List.generate(2000, (i) => i % 251)),
      fileName: 'Clair de Lune - Debussy.pdf',
      pages: 3,
    );
    AppStorage.write('marks/${s.id}', {
      'bookmarks': [
        {'title': 'Coda', 'page': 2},
      ],
    });
    AppStorage.write('ink/${s.id}', {
      '0': [
        {
          'k': 'pen',
          'l': 0,
          'c': 4278190080,
          'w': 2.0,
          'p': [0.1, 0.1, 0.2, 0.2],
        },
      ],
    });
    Library.shared.saveSetlist(
      Setlist(
        id: 'new',
        name: 'Gig',
        meta: '',
        scoreIds: [s.id],
        placeholders: const [(index: 1, note: 'Hymn TBC')],
      ),
    );
    await AppStorage.flush();
    expect(
      Library.shared.byId(s.id).editedAt(ScoreSection.annotations),
      isNotNull,
    );
    final sideA = LocalSide();
    final snapA = await sideA.snapshot();
    final filesA = {
      for (final f in snapA.files.values) f.hash: sideA.file(f.hash)!,
    };
    expect(snapA.scores, hasLength(1));
    final parts = snapA.scores.values.single.sections;
    expect(
      FileRef.inData(parts[ScoreSection.document]!.data, 'pdf'),
      isNotNull,
    );
    expect(parts[ScoreSection.annotations]!.data, isNotNull);

    // Device B: empty; takes everything from A.
    await useFolder(b);
    final sideB = LocalSide();
    final snapB = await sideB.snapshot();
    final plan = await Planner(
      snapB,
      snapA,
      PlannerOptions.of(const SyncOptions(direction: SyncDirection.toThis)),
    ).run();
    final changed = await LocalApplier(
      files: (h) => filesA[h],
      fingerprints: sideB.fingerprints,
    ).apply(plan.here);
    expect(changed, 2); // the score and the setlist

    final got = Library.shared.scores.single;
    expect(got.title, 'Clair de Lune');
    expect(got.uid, s.uid);
    expect(Library.pathOf(got), isNotNull);
    expect(AppStorage.read('marks/${got.id}'), isNotNull);
    expect(AppStorage.read('ink/${got.id}'), isNotNull);
    expect(got.annotated, isTrue);
    final gig = Library.shared.setlists.single;
    expect(gig.scoreIds, [got.id]);
    expect(gig.placeholders.single.note, 'Hymn TBC');

    // Synced again: nothing left to do.
    final again = await Planner(
      await LocalSide().snapshot(),
      snapA,
      const PlannerOptions(
        direction: SyncDirection.twoWay,
        rule: MergeRule.newest,
      ),
    ).run();
    expect(again.changes, 0);
  });

  test('layers travel with the ink on them', () async {
    final a = Directory('${tmp.path}/a')..createSync();
    final b = Directory('${tmp.path}/b')..createSync();
    addTearDown(() {
      SharedLayers.reset();
      ScoreInk.clearCache();
    });
    InkItem on(int layer) => InkItem(
      kind: InkKind.pen,
      layer: layer,
      color: const Color(0xFF111111),
      width: 2,
      points: const [Offset(0.1, 0.1), Offset(0.2, 0.2)],
    );
    const newest = PlannerOptions(
      direction: SyncDirection.twoWay,
      rule: MergeRule.newest,
    );

    // Device A: a score with a layer of its own and ink on a shared one.
    await useFolder(a);
    ScoreInk.clearCache();
    final s = await Library.shared.importPdf(
      Uint8List.fromList(List.generate(2000, (i) => i % 251)),
      fileName: 'Clair de Lune.pdf',
      pages: 3,
    );
    final cues = AnnotationLayer('Cues');
    final unused = AnnotationLayer('Unused');
    SharedLayers.all.addAll([cues, unused]);
    final anna = AnnotationLayer('Anna');
    ScoreInk.of(s.id)
      ..addOwnLayer(anna)
      ..add(0, on(anna.id))
      ..add(1, on(cues.id));
    PrefsStore.save();
    final sideA = LocalSide();
    final snapA = await sideA.snapshot();
    final filesA = {
      for (final f in snapA.files.values) f.hash: sideA.file(f.hash)!,
    };

    await useFolder(b);
    // Dates edits as they're flushed (opening a folder forgets it).
    SectionStamper.install();
    ScoreInk.clearCache();
    SharedLayers.reset();
    final sideB = LocalSide();
    final plan = await Planner(await sideB.snapshot(), snapA, newest).run();
    await LocalApplier(
      files: (h) => filesA[h],
      fingerprints: sideB.fingerprints,
    ).apply(plan.here);
    final got = Library.shared.scores.single;
    final ink = ScoreInk.of(got.id);
    expect(ink.ownLayers.single.id, anna.id);
    expect([for (final l in SharedLayers.all) l.name], ['Cues', 'Performance']);
    expect(ink.showsLayer(ink.on(1).single.layer), isTrue);

    // Hiding a layer is this device's alone: nothing to sync.
    final at = Library.shared.byId(got.id).editedAt(ScoreSection.annotations);
    ink.ownLayers.single.visible = false;
    ink.saveLayers();
    final snapB = await LocalSide().snapshot();
    expect(Library.shared.byId(got.id).editedAt(ScoreSection.annotations), at);
    expect((await Planner(snapB, snapA, newest).run()).changes, 0);

    // Renaming it is an edit of the score.
    ink.ownLayers.single.name = 'Anna K.';
    ink.saveLayers();
    final renamed = await LocalSide().snapshot();
    expect((await Planner(renamed, snapA, newest).run()).there.changes, 1);
  });

  test('a setlist keeps the places of scores in the Trash here', () async {
    await useFolder(Directory('${tmp.path}/a')..createSync());
    final lib = Library.shared;
    final ids = <int>[];
    for (final title in ['Waltz', 'Tango']) {
      final s = Score(id: lib.nextScoreId, title: title);
      lib.add(s);
      ids.add(s.id);
    }
    lib.saveSetlist(Setlist(id: 'new', name: 'Gig', meta: '', scoreIds: ids));
    final group = (await LocalSide().snapshot()).setlists.values.single;
    lib.trashScores([ids.first]);
    final back = setlistFromGroup(group, lib);
    expect(back.scoreIds, ids);
    expect(back.placeholders, isEmpty);
  });

  test('categories travel with their library', () async {
    final a = Directory('${tmp.path}/a')..createSync();
    final b = Directory('${tmp.path}/b')..createSync();

    await useFolder(b);
    final emptyB = await LocalSide().snapshot();
    // A library without categories compares as before they existed.
    expect(emptyB.libraries[MusicLibrary.starterUid]!.data.keys, ['name']);

    await useFolder(a);
    final lib = Library.shared;
    final made = lib.addCategory(MusicLibrary.starterUid, 'Instrument')!;
    lib
      ..editCategory(MusicLibrary.starterUid, made.uid, color: 2, single: true)
      ..addCategoryValue(MusicLibrary.starterUid, made.uid, 'Piano')
      ..addCategoryValue(MusicLibrary.starterUid, made.uid, 'Violin');
    await AppStorage.flush();
    final snapA = await LocalSide().snapshot();

    await useFolder(b);
    final sideB = LocalSide();
    final plan = await Planner(
      await sideB.snapshot(),
      snapA,
      PlannerOptions.of(const SyncOptions(direction: SyncDirection.toThis)),
    ).run();
    await LocalApplier(
      files: (_) => null,
      fingerprints: sideB.fingerprints,
    ).apply(plan.here);

    final c = Library.shared.categoriesOf(MusicLibrary.starterUid).single;
    expect(c.uid, made.uid);
    expect(c.name, 'Instrument');
    expect(c.color, 2);
    expect(c.single, isTrue);
    expect(c.values, ['Piano', 'Violin']);
  });

  test('setlist folders and their order travel, then sync nothing', () async {
    final a = Directory('${tmp.path}/a')..createSync();
    final b = Directory('${tmp.path}/b')..createSync();
    await useFolder(a);
    final gig = Library.shared.saveSetlist(
      const Setlist(id: 'new', name: 'Gig', meta: '', scoreIds: []),
    );
    Library.shared
      ..addSetlistFolder('', 'Empty')
      ..addSetlistFolder('', 'Weddings')
      ..moveSetlistTo(
        gig.id,
        'Weddings',
        order: [SetlistNode.setlistKey(gig.uid)],
      );
    await AppStorage.flush();
    final snapA = await LocalSide().snapshot();

    await useFolder(b);
    final sideB = LocalSide();
    Future<SyncPlan> toThis() async => Planner(
      await sideB.snapshot(),
      snapA,
      PlannerOptions.of(const SyncOptions(direction: SyncDirection.toThis)),
    ).run();
    await LocalApplier(
      files: (_) => null,
      fingerprints: sideB.fingerprints,
    ).apply((await toThis()).here);

    final lib = Library.shared;
    expect(lib.folderTree.folders, unorderedEquals(['Empty', 'Weddings']));
    expect(lib.folderPlaces, {SetlistNode.setlistKey(gig.uid): 0.0});
    expect((await toThis()).changes, 0);
  });

  test('a setlist deleted on one device goes to the Trash on the other, and '
      'recovering it there brings it back', () async {
    final a = Directory('${tmp.path}/a')..createSync();
    final b = Directory('${tmp.path}/b')..createSync();

    /// Syncs the open device with [other], both ways; only the open one
    /// is changed.
    Future<void> sync(Snapshot other) async {
      final side = LocalSide();
      final plan = await Planner(
        await side.snapshot(),
        other,
        const PlannerOptions(
          direction: SyncDirection.twoWay,
          rule: MergeRule.newest,
        ),
      ).run();
      await LocalApplier(
        files: (_) => null,
        fingerprints: side.fingerprints,
      ).apply(plan.here);
      await AppStorage.flush();
    }

    await useFolder(a);
    final gig = Library.shared.saveSetlist(
      const Setlist(
        id: 'new',
        name: 'Gig',
        meta: '',
        scoreIds: [],
        notes: 'Capo',
      ),
    );
    await AppStorage.flush();
    final made = await LocalSide().snapshot();
    await useFolder(b);
    await sync(made);
    final there = Library.shared.setlists.single;

    await useFolder(a);
    Library.shared.deleteSetlist(gig.id);
    await AppStorage.flush();
    // B still has it: it stays deleted here.
    await sync(made);
    expect(Library.shared.setlists, isEmpty);
    final deleted = await LocalSide().snapshot();

    await useFolder(b);
    await sync(deleted);
    expect(Library.shared.setlists, isEmpty);
    expect(Library.shared.trashedSetlists.single.setlist.notes, 'Capo');
    Library.shared.recoverSetlist(there.id);
    await AppStorage.flush();
    await sync(deleted);
    expect(Library.shared.setlists.single.notes, 'Capo');
    final recovered = await LocalSide().snapshot();

    await useFolder(a);
    expect(Library.shared.isSetlistTrashed(gig.id), isTrue);
    await sync(recovered);
    expect(Library.shared.setlists.single.id, gig.id);
    expect(Library.shared.trashedSetlists, isEmpty);
  });

  /// Device A's library brought to device B, which has been there before.
  Future<void> bring(Snapshot from, Map<String, File> files) async {
    final side = LocalSide();
    final plan = await Planner(
      await side.snapshot(),
      from,
      PlannerOptions.of(const SyncOptions(direction: SyncDirection.toThis)),
    ).run();
    await LocalApplier(
      files: (h) => files[h] ?? side.file(h),
      fingerprints: side.fingerprints,
    ).apply(plan.here);
  }

  Future<(Snapshot, Map<String, File>)> taken() async {
    await AppStorage.flush();
    final side = LocalSide();
    final snap = await side.snapshot();
    return (
      snap,
      {for (final f in snap.files.values) f.hash: side.file(f.hash)!},
    );
  }

  Future<Score> imported(String title, int seed) => Library.shared.importPdf(
    Uint8List.fromList(List.generate(2000, (i) => (i * seed) % 251)),
    fileName: '$title.pdf',
    pages: 1,
  );

  test('a score taken out of its last category leaves it on the other '
      'device', () async {
    final a = Directory('${tmp.path}/a')..createSync();
    final b = Directory('${tmp.path}/b')..createSync();
    await useFolder(a);
    var lib = Library.shared;
    final c = lib.addCategory(MusicLibrary.starterUid, 'Instrument')!;
    lib.addCategoryValue(MusicLibrary.starterUid, c.uid, 'Piano');
    final s = await imported('Waltz', 1);
    lib.update(
      lib
          .byId(s.id)
          .copyWith(
            categories: {
              c.uid: ['Piano'],
            },
          ),
    );
    final (first, files) = await taken();
    await useFolder(b);
    await bring(first, files);
    expect(Library.shared.scores.single.categories, {
      c.uid: ['Piano'],
    });

    await useFolder(a);
    lib = Library.shared;
    lib.update(lib.byId(s.id).copyWith(categories: const {}));
    final (second, _) = await taken();
    await useFolder(b);
    await bring(second, files);
    expect(Library.shared.scores.single.categories, isEmpty);
  });

  test('two scores that swapped PDFs each get the right one', () async {
    final a = Directory('${tmp.path}/a')..createSync();
    final b = Directory('${tmp.path}/b')..createSync();
    Map<String, List<int>> music() => {
      for (final s in Library.shared.scores)
        s.title: File(Library.pathOf(s)!).readAsBytesSync(),
    };
    await useFolder(a);
    final one = await imported('One', 1);
    final two = await imported('Two', 3);
    final (first, files) = await taken();
    await useFolder(b);
    await bring(first, files);
    final before = music();

    await useFolder(a);
    final lib = Library.shared;
    final (pdf1, pdf2) = (
      File(Library.pathOf(lib.byId(one.id))!).readAsBytesSync(),
      File(Library.pathOf(lib.byId(two.id))!).readAsBytesSync(),
    );
    await lib.replacePdf(lib.byId(one.id), pdf2);
    await lib.replacePdf(lib.byId(two.id), pdf1);
    final (second, _) = await taken();
    await useFolder(b);
    // Left by a save there that failed.
    final path = Library.pathOf(Library.shared.scores.first)!;
    File('$path.before.tmp').writeAsStringSync('old');
    // Nothing comes over: B has both files already, in each other's place.
    await bring(second, const {});
    expect(music(), {'One': before['Two'], 'Two': before['One']});
    await useFolder(b);
    expect(music(), {'One': before['Two'], 'Two': before['One']});
  });

  test('a button opens the same score on both devices, also when the sync '
      'pairs that score with one here', () async {
    final a = Directory('${tmp.path}/a')..createSync();
    final b = Directory('${tmp.path}/b')..createSync();
    await useFolder(a);
    final one = await imported('One', 1);
    final two = await imported('Two', 3);
    AppStorage.write('marks/${one.id}', {
      'buttons': [
        {
          'page': 0,
          'at': [0.5, 0.5],
          'action': 'openScore',
          'value': formatScoreAt(two.uid, 4),
        },
      ],
    });
    final (snap, files) = await taken();

    // B has its own copy of Two, under another uid and number.
    await useFolder(b);
    await imported('Other', 5);
    await imported('Two', 3);
    final side = LocalSide();
    final plan = await Planner(
      await side.snapshot(),
      snap,
      const PlannerOptions(
        direction: SyncDirection.twoWay,
        rule: MergeRule.newest,
      ),
    ).run();
    await LocalApplier(
      files: (h) => files[h] ?? side.file(h),
      fingerprints: side.fingerprints,
    ).apply(plan.here);
    ScoreMarks.clearCache();
    final here = Library.shared.scores.firstWhere((s) => s.title == 'One');
    final at = parseScoreAt(ScoreMarks.of(here.id).buttons.single.value);
    expect(scoreNamed(at)?.title, 'Two');
    expect(at!.page, 4);

    // A's button follows its score to the uid they now share.
    final wanted = Library.shared.scores.firstWhere((s) => s.title == 'Two');
    await AppStorage.flush();
    await useFolder(a);
    final sideA = LocalSide();
    await sideA.snapshot();
    await LocalApplier(
      files: sideA.file,
      fingerprints: sideA.fingerprints,
    ).apply(plan.there);
    ScoreMarks.clearCache();
    final onA = parseScoreAt(ScoreMarks.of(one.id).buttons.single.value);
    expect(onA!.ref, wanted.uid);
    expect(scoreNamed(onA)?.title, 'Two');
  });
}
