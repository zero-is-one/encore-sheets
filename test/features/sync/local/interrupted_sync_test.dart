import 'dart:io';
import 'dart:typed_data';

import 'package:encore_sheets/core/library/earlier_versions.dart';
import 'package:encore_sheets/core/library/file_hash.dart';
import 'package:encore_sheets/core/library/library.dart';
import 'package:encore_sheets/core/library/library_import.dart';
import 'package:encore_sheets/core/models/score_section.dart';
import 'package:encore_sheets/core/storage/app_storage.dart';
import 'package:encore_sheets/features/reader/annotation/layers/shared_layers.dart';
import 'package:encore_sheets/features/reader/marks/button_score.dart';
import 'package:encore_sheets/features/reader/marks/score_marks.dart';
import 'package:encore_sheets/features/sync/local/applier.dart';
import 'package:encore_sheets/features/sync/local/local_side.dart';
import 'package:encore_sheets/features/sync/model/snapshot.dart';
import 'package:encore_sheets/features/sync/model/sync_plan.dart';
import 'package:encore_sheets/features/sync/run/sync_peer.dart';
import 'package:encore_sheets/features/trash/earlier_version_actions.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late Directory tmp;

  setUp(() async {
    tmp = Directory.systemTemp.createTempSync('encore-stopped-');
    await AppStorage.init(dir: tmp);
    await Library.load();
  });

  tearDown(() async {
    await AppStorage.flush();
    await Library.close();
    AppStorage.reset();
    tmp.deleteSync(recursive: true);
  });

  final at = DateTime.utc(2026, 5);
  final pdf = Uint8List.fromList(List.generate(2000, (i) => i % 251));

  /// The PDF of score [name].
  Uint8List pdfOf(String name) =>
      Uint8List.fromList([...pdf, ...name.codeUnits]);

  PutScore incoming(String name, {bool marked = true}) => PutScore(
    SideScore(
      uid: 'uid-$name',
      title: name,
      sections: {
        ScoreSection.document: SectionValue(
          at: at,
          data: {
            'pages': 1,
            'pdf': FileRef(
              hash: hashBytes(pdfOf(name)),
              size: 2000 + name.length,
            ).toJson(),
          },
        ),
        ScoreSection.details: SectionValue(
          at: at,
          data: {
            'title': name,
            if (marked)
              'marks': {
                'bookmarks': [
                  {'title': 'Coda', 'page': 0},
                ],
              },
          },
        ),
        if (marked)
          ScoreSection.annotations: SectionValue(
            at: at,
            data: {
              '0': [
                {
                  'k': 'pen',
                  'l': 0,
                  'c': 4278190080,
                  'w': 2.0,
                  'p': [0.1, 0.1, 0.2, 0.2],
                },
              ],
            },
          ),
      },
    ),
    isNew: true,
  );

  Future<int> sync(List<PutScore> puts, {String? failsAt}) {
    final files = {
      for (final p in puts)
        hashBytes(pdfOf(p.score.title)): p.score.title == failsAt
            ? null
            : (File('${tmp.path}/${p.score.title}.pdf')
                ..writeAsBytesSync(pdfOf(p.score.title))),
    };
    return LocalApplier(
      files: (h) => files[h] ?? (throw const FileSystemException('full')),
      fingerprints: LocalSide().fingerprints,
    ).apply(SidePlan()..ops.addAll(puts));
  }

  test('a sync that stopped leaves its markings on no other score', () async {
    await expectLater(
      sync([incoming('One'), incoming('Two')], failsAt: 'Two'),
      throwsA(isA<FileSystemException>()),
    );
    await AppStorage.flush();
    await Library.load();
    expect(Library.shared.scores, isEmpty);

    final mine = await Library.shared.importPdf(
      pdf,
      fileName: 'Mine.pdf',
      pages: 1,
    );
    expect(AppStorage.read('marks/${mine.id}'), isNull);
    expect(AppStorage.read('ink/${mine.id}'), isNull);

    // The next sync takes the ids it left, without what was under them.
    await sync([incoming('Three', marked: false), incoming('One')]);
    await Library.load();
    final lib = Library.shared;
    final three = lib.scoreByUid('uid-Three')!;
    expect(three.id, lessThan(mine.id));
    expect(AppStorage.read('marks/${three.id}'), isNull);
    expect(AppStorage.read('ink/${three.id}'), isNull);
    final one = lib.scoreByUid('uid-One')!;
    expect(AppStorage.read('ink/${one.id}'), isNotNull);
    expect({for (final s in lib.scores) s.id}, hasLength(3));
    expect(AppStorage.read('score_ids')!.keys, ['erased']);
  });

  test('a sync that stopped has the layers of its markings, and buttons that '
      'open a score paired by it', () async {
    addTearDown(SharedLayers.reset);
    final mine = await Library.shared.importPdf(
      pdfOf('Mine'),
      fileName: 'Mine.pdf',
      pages: 1,
    );
    final holder = await Library.shared.importPdf(
      pdfOf('Holder'),
      fileName: 'Holder.pdf',
      pages: 1,
    );
    ScoreMarks.of(holder.id)
      ..buttons.add(
        PageButton(
          page: 0,
          at: const Offset(0.5, 0.5),
          label: '',
          action: ButtonAction.openScore,
          value: formatScoreAt(mine.uid, 0),
        ),
      )
      ..changed();
    await expectLater(
      LocalApplier(
        files: (_) => throw const FileSystemException('full'),
        fingerprints: LocalSide().fingerprints,
      ).apply(
        SidePlan()
          ..layers.addAll({'7001': 'Cues'})
          ..ops.addAll([
            ReUid(from: mine.uid, to: 'uid-theirs'),
            incoming('New'),
          ]),
      ),
      throwsA(isA<FileSystemException>()),
    );
    await AppStorage.flush();
    ScoreMarks.clearCache();
    expect(Library.shared.byId(mine.id).uid, 'uid-theirs');
    expect(
      scoreNamed(parseScoreAt(ScoreMarks.of(holder.id).buttons.single.value))
          ?.id,
      mine.id,
    );
    expect(SharedLayers.byId(7001)?.name, 'Cues');
    expect('${AppStorage.read('prefs')?['layers']}', contains('Cues'));
  });

  test('syncs that stop before a PDF is replaced leave no copy of it, and the '
      'earlier versions stay', () async {
    final mine = await Library.shared.importPdf(
      pdf,
      fileName: 'Mine.pdf',
      pages: 1,
    );
    final versions = EarlierVersions.shared;
    for (var i = 0; i < EarlierVersions.maxPerScore; i++) {
      await keepEarlierVersion(mine);
    }
    List<int> ids() => [for (final v in versions.all) v.id];
    final kept = ids();
    final next = pdfOf('next');
    final file = File('${tmp.path}/next.pdf');
    Future<void> sync() =>
        LocalApplier(
          files: (_) => file,
          fingerprints: LocalSide().fingerprints,
        ).apply(
          SidePlan()
            ..ops.add(
              PutScore(
                SideScore(
                  uid: mine.uid,
                  title: mine.title,
                  sections: {
                    ScoreSection.document: SectionValue(
                      at: at,
                      data: {
                        'pages': 1,
                        'pdf': FileRef(
                          hash: hashBytes(next),
                          size: next.length,
                        ).toJson(),
                      },
                    ),
                  },
                ),
                isNew: false,
              ),
            ),
        );
    // Edited since the sync read it.
    file.writeAsBytesSync(pdfOf('other'));
    for (var i = 0; i < 2; i++) {
      await expectLater(sync(), throwsA(isA<SyncConflict>()));
      expect(ids(), kept);
    }
    file.writeAsBytesSync(next);
    await sync();
    expect(ids().skip(1), kept.take(EarlierVersions.maxPerScore - 1));
    expect((await versions.read(versions.all.first)).pdf, pdf);
  });
}
