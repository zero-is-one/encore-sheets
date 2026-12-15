import 'dart:io';
import 'dart:typed_data';

import 'package:encore_sheets/core/library/library.dart';
import 'package:encore_sheets/core/library/library_import.dart';
import 'package:encore_sheets/core/models/music_library.dart';
import 'package:encore_sheets/core/models/score_section.dart';
import 'package:encore_sheets/core/models/setlist.dart';
import 'package:encore_sheets/core/models/setlist_folders.dart';
import 'package:encore_sheets/core/storage/app_storage.dart';
import 'package:encore_sheets/features/sync/engine/planner.dart';
import 'package:encore_sheets/features/sync/local/applier.dart';
import 'package:encore_sheets/features/sync/local/local_side.dart';
import 'package:encore_sheets/features/sync/local/section_stamper.dart';
import 'package:encore_sheets/features/sync/model/snapshot.dart';
import 'package:encore_sheets/features/sync/model/sync_options.dart';
import 'package:encore_sheets/features/sync/model/sync_plan.dart';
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
      SyncRules.withDirection(const SyncOptions(), SyncDirection.toThis),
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
      const SyncOptions(
        direction: SyncDirection.twoWay,
        rule: MergeRule.newest,
      ),
    ).run();
    expect(again.changes, 0);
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
      SyncRules.withDirection(const SyncOptions(), SyncDirection.toThis),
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
      SyncRules.withDirection(const SyncOptions(), SyncDirection.toThis),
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
}
