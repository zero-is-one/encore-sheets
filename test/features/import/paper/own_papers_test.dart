import 'dart:io';
import 'dart:typed_data';

import 'package:encore_sheets/core/library/library.dart';
import 'package:encore_sheets/core/storage/app_storage.dart';
import 'package:encore_sheets/features/import/paper/own_papers.dart';
import 'package:encore_sheets/features/import/paper/paper.dart';
import 'package:encore_sheets/features/import/paper/paper_pdf.dart';
import 'package:encore_sheets/features/import/templates.dart';
import 'package:encore_sheets/features/sync/engine/planner.dart';
import 'package:encore_sheets/features/sync/engine/planner_options.dart';
import 'package:encore_sheets/features/sync/engine/snapshot_ops.dart';
import 'package:encore_sheets/features/sync/local/applier.dart';
import 'package:encore_sheets/features/sync/local/local_side.dart';
import 'package:encore_sheets/features/sync/model/snapshot.dart';
import 'package:encore_sheets/features/sync/model/sync_options.dart';
import 'package:encore_sheets/features/sync/model/sync_plan.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pdf/pdf.dart' show PdfPageFormat;
import 'package:pdf/widgets.dart' as pw;
import 'package:pdfrx/pdfrx.dart';

import '../../../helpers/full_disk.dart';

const _newest = PlannerOptions(
  direction: SyncDirection.twoWay,
  rule: MergeRule.newest,
);

Uint8List _bytes(int seed) =>
    Uint8List.fromList(List.generate(500, (i) => (i * seed) % 251));

Future<void> _useFolder(Directory dir) async {
  await AppStorage.flush();
  AppStorage.reset();
  await AppStorage.init(dir: dir);
  await Library.load();
  OwnPapers.shared.reload();
}

void main() {
  test('a longer score repeats a paper’s pages in order', () {
    expect(repeatedPages(2, 6), [0, 1, 0, 1, 0, 1]);
    expect(repeatedPages(3, 2), [0, 1]);
    expect(repeatedPages(1, 3), [0, 0, 0]);
  });

  test('a template makes as many pages as asked', () async {
    for (final n in [1, 5]) {
      final pdf = String.fromCharCodes(
        await paperPdf(const BuiltInPaper(ScoreTemplate.grand), n),
      );
      expect(RegExp(r'/Type\s*/Page\b').allMatches(pdf), hasLength(n));
    }
  });

  test('a lead sheet has its title line on the first page only', () {
    final first = paperLines(ScoreTemplate.lead, first: true);
    final rest = paperLines(ScoreTemplate.lead, first: false);
    expect(first, hasLength(1 + 8 * 5));
    expect(rest, hasLength(9 * 5));
    for (final t in ScoreTemplate.values) {
      for (final l in paperLines(t, first: true)) {
        expect(l.y2, lessThanOrEqualTo(paperArea.height));
        expect(l.x2, lessThanOrEqualTo(paperArea.width));
      }
    }
  });

  group('kept in the library folder', () {
    late Directory tmp;
    late Directory a;
    late Directory b;

    setUp(() async {
      tmp = Directory.systemTemp.createTempSync('encore-papers-');
      a = Directory('${tmp.path}/a')..createSync();
      b = Directory('${tmp.path}/b')..createSync();
      await _useFolder(a);
    });

    tearDown(() async {
      await AppStorage.flush();
      await Library.close();
      AppStorage.reset();
      OwnPapers.shared.reload();
      tmp.deleteSync(recursive: true);
    });

    test('one that doesn’t fit leaves nothing behind', () async {
      await expectLater(
        onFullDisk(() => OwnPapers.shared.add('Big', _bytes(3), pages: 1)),
        throwsA(isA<FileSystemException>()),
      );
      expect(OwnPapers.shared.items, isEmpty);
      expect(Directory(AppStorage.file('papers').path).listSync(), isEmpty);
    });

    test('papers and the last one used come back after a restart', () async {
      final p = await OwnPapers.shared.add('Studio', _bytes(3), pages: 2);
      OwnPapers.shared.lastUsed = p;
      await _useFolder(b);
      expect(OwnPapers.shared.items, isEmpty);
      expect(OwnPapers.shared.lastUsed.key, 'staff');

      await _useFolder(a);
      final got = OwnPapers.shared.items.single;
      expect((got.name, got.pages), ('Studio', 2));
      expect(OwnPapers.shared.lastUsed.key, p.uid);
      expect(await OwnPapers.shared.read(got), _bytes(3));
    });

    test('removing keeps the PDF, so Undo brings the paper back', () async {
      final p = await OwnPapers.shared.add('Studio', _bytes(3), pages: 1);
      OwnPapers.shared.remove(p.uid);
      expect(OwnPapers.shared.gone.keys, [p.uid]);
      expect(AppStorage.file(p.file).existsSync(), isTrue);
      OwnPapers.shared.restore(p, 0);
      expect(OwnPapers.shared.gone, isEmpty);
      expect(await OwnPapers.shared.read(p), _bytes(3));
    });

    test('a score of an own paper has its real pages, in order', () async {
      await pdfrxInitialize();
      // A portrait page and a landscape one, to tell them apart.
      final sheet = pw.Document()
        ..addPage(pw.Page(build: (_) => pw.Text('Studio')))
        ..addPage(
          pw.Page(
            pageFormat: PdfPageFormat.a4.landscape,
            build: (_) => pw.Text('Notes'),
          ),
        );
      final p = await OwnPapers.shared.add(
        'Studio',
        await sheet.save(),
        pages: 2,
      );
      final made = await PdfDocument.openData(await paperPdf(p, 5));
      addTearDown(made.dispose);
      expect(
        [for (final page in made.pages) page.width > page.height],
        [false, true, false, true, false],
      );
      expect((await made.pages[3].loadText())?.fullText, contains('Notes'));
    });

    /// What A has, and its files.
    Future<(Snapshot, File? Function(String))> read() async {
      final side = LocalSide();
      final snap = await side.snapshot();
      return (snap, {for (final h in snap.files.keys) h: side.file(h)}.lookup);
    }

    /// Brings this library up to date with [there].
    Future<SyncPlan> sync(Snapshot there, File? Function(String) files) async {
      final side = LocalSide();
      final plan = await Planner(await side.snapshot(), there, _newest).run();
      await LocalApplier(
        files: files,
        fingerprints: side.fingerprints,
      ).apply(plan.here);
      return plan;
    }

    test('sync carries papers: added, renamed, removed', () async {
      final p = await OwnPapers.shared.add('Studio', _bytes(3), pages: 2);
      var (snapA, filesA) = await read();
      expect(snapA.papers.keys, [p.uid]);
      expect(snapA.files, hasLength(1));
      // As sent to another device or kept in a folder.
      snapA = Snapshot.fromJson(snapA.toJson());

      await _useFolder(b);
      await sync(snapA, filesA);
      final got = OwnPapers.shared.items.single;
      expect((got.uid, got.name, got.pages), (p.uid, 'Studio', 2));
      expect(got.addedAt, p.addedAt);
      expect(await OwnPapers.shared.read(got), _bytes(3));
      expect((await sync(snapA, filesA)).changes, 0);

      // Renamed on B: A is to get the name, not the file again.
      OwnPapers.shared.rename(p.uid, 'Theory');
      var (snapB, filesB) = await read();
      await _useFolder(a);
      final renamed = await sync(snapB, filesB);
      expect(OwnPapers.shared.items.single.name, 'Theory');
      expect(renamed.here.files, isEmpty);

      // Removed on A: B loses it too.
      OwnPapers.shared.remove(p.uid);
      (snapA, filesA) = await read();
      expect(snapA.papers, isEmpty);
      await _useFolder(b);
      await sync(snapA, filesA);
      expect(OwnPapers.shared.items, isEmpty);

      // A folder's copy of the library follows the same changes.
      (snapB, filesB) = await read();
      final folder = Snapshot(papers: {p.uid: _group(p)});
      final plan = await Planner(snapB, folder, _newest).run();
      applyToSnapshot(folder, plan.there);
      expect(folder.papers, isEmpty);
      expect(folder.gonePapers.keys, [p.uid]);
    });

    test('a side missing the PDF gets it, and never passes it on', () async {
      final p = await OwnPapers.shared.add('Studio', _bytes(3), pages: 1);
      final (snapA, filesA) = await read();
      await _useFolder(b);
      await sync(snapA, filesA);
      await AppStorage.file(p.file).delete();

      final (without, _) = await read();
      expect(without.papers[p.uid]!.pdf, isNull);
      final out = await Planner(without, Snapshot(), _newest).run();
      expect(_paperChanges(out.there), isEmpty);

      final plan = await sync(snapA, filesA);
      expect(_paperChanges(plan.there), isEmpty);
      expect(await OwnPapers.shared.read(p), _bytes(3));
    });
  });
}

Iterable<SyncOp> _paperChanges(SidePlan p) =>
    p.ops.where((o) => o is PutGroup && o.kind == GroupKind.paper);

/// [p] as a folder that never heard it was removed still has it.
SideGroup _group(OwnPaper p) => SideGroup(
  uid: p.uid,
  name: p.name,
  at: p.updatedAt,
  data: {
    'name': p.name,
    'pages': p.pages,
    'pdf': const FileRef(hash: 'h', size: 1).toJson(),
  },
);

extension on Map<String, File?> {
  File? lookup(String hash) => this[hash];
}
