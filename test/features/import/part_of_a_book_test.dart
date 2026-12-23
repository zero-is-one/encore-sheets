import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:encore_sheets/core/library/library.dart';
import 'package:encore_sheets/core/models/setlist.dart';
import 'package:encore_sheets/core/storage/app_storage.dart';
import 'package:encore_sheets/features/import/import_options.dart';
import 'package:encore_sheets/features/import/job/import_job.dart';
import 'package:encore_sheets/features/import/job/import_report.dart';
import 'package:encore_sheets/features/import/job/import_units.dart';
import 'package:encore_sheets/features/import/widgets/import_run_dialog.dart';
import 'package:file_selector/file_selector.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pdfrx/pdfrx.dart';

import '../../helpers/localized_app.dart';

/// Has one tune of its book in the library, and gets the other when tried
/// again.
class _Book extends ImportJob {
  _Book(List<ImportUnit> units, {this.again = false})
    : super(units, const ImportOptions(), library: Library.sample());

  final bool again;

  @override
  ImportJob retry(List<ImportUnit> units) => _Book(units, again: true);

  @override
  Future<ImportReport> run() async => ImportReport([
    ImportOutcome(
      units.single.name,
      scores: [library.scores[again ? 1 : 0]],
      problem: again ? null : ImportProblem.failed,
      unit: again ? null : units.single,
    ),
  ], total: 1);
}

/// An ABC book some of whose tunes can't be added.
void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  test('the tunes that could be added go in the setlist, the others when '
      'tried again', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await pdfrxInitialize();
    final dir = Directory.systemTemp.createTempSync('part_of_a_book');
    addTearDown(() {
      try {
        dir.deleteSync(recursive: true);
      } on FileSystemException {
        // Windows may hold a file open a moment longer.
      }
    });
    await AppStorage.init(dir: dir);
    final library = Library.shared;
    final set = library.saveSetlist(
      const Setlist(id: 'new', name: 'Session', meta: '', scoreIds: []),
    );
    const book =
        'X:1\nT:One\nK:C\nCDEF|]\n'
        'X:2\nT:Two\nK:C\nDEFG|]\n'
        'X:3\nT:Three\nK:C\nEFGA|]\n';
    final unit = ImportUnit(ImportKind.notation, [
      XFile.fromData(
        Uint8List.fromList(utf8.encode(book)),
        name: 'book.abc',
        path: 'book.abc',
      ),
    ]);
    // The second tune's PDF can't be saved.
    final second = library.reserveScoreId() + 2;
    final blocked = AppStorage.file('scores/$second.pdf');
    Directory('${blocked.path}/x').createSync(recursive: true);

    final job = ImportJob(
      [unit],
      ImportOptions(
        duplicates: DuplicateRule.addAgain,
        groups: ImportGroups(setlists: [set.id]),
      ),
      library: library,
    );
    List<String> setlist() => [
      for (final id in library.setlistById(set.id)!.scoreIds)
        library.byId(id).title,
    ];
    final report = await job.run();
    expect([for (final s in report.added) s.title], ['One', 'Three']);
    expect(report.retryable.single.unit, unit);
    expect(setlist(), ['One', 'Three']);

    final again = await job.retry([unit]).run();
    expect([for (final s in again.added) s.title], ['Two']);
    expect(again.problems, isEmpty);
    expect(setlist(), ['One', 'Three', 'Two']);
  });

  testWidgets('the results count the scores of both tries', (tester) async {
    final unit = ImportUnit(ImportKind.notation, const [], name: 'book.abc');
    ImportReport? report;
    await tester.pumpWidget(
      LocalizedApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () async =>
                report = await runImportDialog(context, _Book([unit])),
            child: const Text('go'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('go'));
    await tester.pumpAndSettle();
    expect(find.text('Added 1 score'), findsOneWidget);
    await tester.tap(find.text('Retry failed'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    expect(report!.added, hasLength(2));
  });
}
