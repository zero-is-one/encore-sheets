import 'dart:io';

import 'package:encore_sheets/core/sample_data/sample_library.dart';
import 'package:encore_sheets/core/storage/app_storage.dart';
import 'package:encore_sheets/core/widgets/score_document.dart';
import 'package:encore_sheets/features/reader/tabs/reader_tabs.dart';
import 'package:encore_sheets/features/reader/tabs/tab_documents.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pdfrx/pdfrx.dart';

class _Document extends Fake implements PdfDocument {
  bool disposed = false;

  @override
  final List<PdfPage> pages = [];

  @override
  Future<void> dispose() async => disposed = true;
}

/// [score]'s PDF, open as in the reader; [close] as it leaves.
({_Document document, void Function() close}) _open(Score score) {
  final document = _Document();
  final open = scoreDocumentRef(score).resolveListenable();
  void listener() {}
  open
    ..addListener(listener)
    ..setDocument(document);
  return (document: document, close: () => open.removeListener(listener));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  // A PDF each: the samples share one.
  final scores = [
    for (final s in sampleScores.take(6))
      s.copyWith(file: 'asset:test/${s.id}.pdf'),
  ];
  late ReaderTabs tabs;
  late TabDocuments documents;

  setUp(() {
    tabs = ReaderTabs();
    documents = TabDocuments(tabs);
  });
  tearDown(() => documents.releaseAll());

  /// Reads [score] in a tab of its own, then leaves it.
  ({ReaderTab tab, _Document document}) leave(Score score) {
    final tab = tabs.add(score);
    final reader = _open(score);
    documents.keep(tab, score, reader.document, {1});
    reader.close();
    return (tab: tab, document: reader.document);
  }

  test('the PDF of a tab left stays open, so going back is at once', () {
    final a = leave(scores[0]);
    tabs.add(scores[1]);
    expect(a.document.disposed, isFalse);
    var shown = false;
    documents.ready(scores[0], () => shown = true);
    expect(shown, isTrue, reason: 'in the same frame');
    documents.release(a.tab);
    expect(a.document.disposed, isTrue);
  });

  test('closing the tab, or opening another score in it, lets go', () {
    final a = leave(scores[0]);
    final b = leave(scores[1]);
    tabs.close(tabs.tabs.indexOf(a.tab));
    expect(a.document.disposed, isTrue);
    expect(b.document.disposed, isFalse);
    tabs.showing(scores[2]);
    expect(b.document.disposed, isTrue);
  });

  test('only the last tabs left are kept', () {
    final left = [for (final s in scores) leave(s)];
    expect(documents.count, 4);
    expect(
      [for (final l in left) l.document.disposed],
      [true, true, false, false, false, false],
    );
  });

  testWidgets('a PDF found too late is not held for good', (tester) async {
    final dir = Directory.systemTemp.createTempSync('encore-tab-');
    await tester.runAsync(() => AppStorage.init(dir: dir));
    addTearDown(() {
      AppStorage.reset();
      Library.invalidateFiles();
      dir.deleteSync(recursive: true);
    });
    Library.invalidateFiles();
    const score = Score(id: 801, title: 'Slow', file: 'scores/801.pdf');
    AppStorage.file(score.file!)
      ..parent.createSync(recursive: true)
      ..writeAsBytesSync([0]);
    var shown = 0;
    // The disk answers only once real time passes.
    documents.ready(score, () => shown++);
    await tester.pump(const Duration(seconds: 2));
    expect(shown, 1);
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    await tester.pump();
    expect(Library.fileChecked(score), isTrue);
    final reader = _open(score);
    reader.close();
    expect(reader.document.disposed, isTrue);
  });

  test('files about to be replaced, or low memory, let go of all', () {
    final a = leave(scores[0]);
    Library.filesReplacing!();
    expect(a.document.disposed, isTrue);
    final b = leave(scores[1]);
    documents.didHaveMemoryPressure();
    expect(b.document.disposed, isTrue);
  });
}
