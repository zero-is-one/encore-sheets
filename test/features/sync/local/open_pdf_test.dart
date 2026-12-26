import 'dart:io';
import 'dart:typed_data';

import 'package:encore_sheets/core/library/file_hash.dart';
import 'package:encore_sheets/core/library/library.dart';
import 'package:encore_sheets/core/library/library_import.dart';
import 'package:encore_sheets/core/models/score.dart';
import 'package:encore_sheets/core/models/score_section.dart';
import 'package:encore_sheets/core/pdf/open_documents.dart';
import 'package:encore_sheets/core/storage/app_storage.dart';
import 'package:encore_sheets/core/storage/backup.dart';
import 'package:encore_sheets/features/sync/local/applier.dart';
import 'package:encore_sheets/features/sync/local/local_side.dart';
import 'package:encore_sheets/features/sync/model/snapshot.dart';
import 'package:encore_sheets/features/sync/model/sync_plan.dart';
import 'package:flutter_test/flutter_test.dart';

/// A reader with a score's PDF open. (Only Windows keeps an open file from
/// being replaced.)
class _Reader implements OpenDocumentHolder {
  _Reader(this.pdf) : _open = pdf.openSync();

  final File pdf;
  RandomAccessFile? _open;

  /// What it opened again.
  List<int>? again;

  @override
  void closeDocuments() =>
      Future<void>.delayed(const Duration(milliseconds: 150), () {
        _open?.closeSync();
        _open = null;
      });

  @override
  void reopenDocuments() => again = pdf.readAsBytesSync();
}

void main() {
  late Directory tmp;

  setUp(() async {
    tmp = Directory.systemTemp.createTempSync('encore-open-');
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
  Uint8List pdf(int seed) =>
      Uint8List.fromList(List.generate(2000, (i) => i % seed));

  PutScore put(Score s, String hash, {int pages = 5, bool isNew = false}) =>
      PutScore(
        SideScore(
          uid: s.uid,
          title: s.title,
          sections: {
            ScoreSection.document: SectionValue(
              at: at,
              data: {
                'pages': pages,
                'pdf': FileRef(hash: hash, size: 2000).toJson(),
              },
            ),
          },
        ),
        isNew: isNew,
      );

  Future<Score> import() =>
      Library.shared.importPdf(pdf(251), fileName: 'Mine.pdf', pages: 1);

  LocalApplier applier() => LocalApplier(
    files: (h) => h == 'gone'
        ? throw const FileSystemException('full')
        : (File('${tmp.path}/in.pdf')..writeAsBytesSync(pdf(99))),
    fingerprints: LocalSide().fingerprints,
  );

  test('the score open in the reader gets its new PDF', () async {
    final s = await import();
    final reader = _Reader(AppStorage.file(s.file!));
    OpenDocuments.add(reader);
    addTearDown(() => OpenDocuments.remove(reader));
    await applier().apply(SidePlan()..ops.add(put(s, hashBytes(pdf(99)))));
    if (Platform.isWindows) {
      expect(reader.again, pdf(99));
    } else {
      reader._open?.closeSync();
    }
    expect(AppStorage.file(s.file!).readAsBytesSync(), pdf(99));
    expect(Library.shared.byId(s.id).pages, 5);
  });

  test('a score window with the PDF open closes for the new one', () async {
    final s = await import();
    final window = AppStorage.file(s.file!).openSync();
    var asked = 0;
    Backups.beforeReplacing = () async {
      asked++;
      window.closeSync();
    };
    addTearDown(() => Backups.beforeReplacing = null);
    await applier().apply(SidePlan()..ops.add(put(s, hashBytes(pdf(99)))));
    if (Platform.isWindows) {
      expect(asked, 1);
    } else {
      window.closeSync();
    }
    expect(AppStorage.file(s.file!).readAsBytesSync(), pdf(99));
  });

  test('a score that got its new PDF has its page count, also when the sync '
      'then fails', () async {
    final s = await import();
    var told = 0;
    void hear() => told++;
    final lib = Library.shared..addListener(hear);
    addTearDown(() => lib.removeListener(hear));
    await expectLater(
      applier().apply(
        SidePlan()
          ..ops.addAll([
            put(s, hashBytes(pdf(99))),
            put(
              const Score(id: 9, title: 'Other', uid: 'other'),
              'gone',
              isNew: true,
            ),
          ]),
      ),
      throwsA(isA<FileSystemException>()),
    );
    expect(AppStorage.file(s.file!).readAsBytesSync(), pdf(99));
    expect(lib.scores.single.pages, 5);
    expect(told, greaterThan(0));
  });
}
