import 'dart:async';

import 'package:encore_sheets/core/library/library.dart';
import 'package:encore_sheets/features/import/import_options.dart';
import 'package:encore_sheets/features/import/job/import_job.dart';
import 'package:encore_sheets/features/import/job/import_report.dart';
import 'package:encore_sheets/features/import/job/import_units.dart';
import 'package:encore_sheets/features/import/widgets/import_run_dialog.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/localized_app.dart';

/// Three files: the first fails, then the import is cancelled. Trying the
/// failed one again works.
class _Job extends ImportJob {
  _Job(List<ImportUnit> units, {this.again = false})
    : super(units, const ImportOptions(), library: Library.sample());

  final bool again;

  @override
  ImportJob retry(List<ImportUnit> units) => _Job(units, again: true);

  @override
  Future<ImportReport> run() async => again
      ? ImportReport([ImportOutcome(units.first.name)], total: 1)
      : ImportReport(
          [
            ImportOutcome(
              units.first.name,
              problem: ImportProblem.failed,
              unit: units.first,
            ),
          ],
          total: 3,
          cancelled: true,
        );
}

/// A book of tunes, two of which couldn't be read.
class _Book extends ImportJob {
  _Book()
    : super(
        [ImportUnit(ImportKind.notation, const [], name: 'book.abc')],
        const ImportOptions(),
        library: Library.sample(),
      );

  @override
  Future<ImportReport> run() async =>
      ImportReport([ImportOutcome(units.single.name, leftOut: 2)], total: 1);
}

/// One file, added once [finish] says so.
class _Slow extends ImportJob {
  _Slow()
    : super(
        [ImportUnit(ImportKind.pdf, const [], name: 'a.pdf')],
        const ImportOptions(),
        library: Library.sample(),
      );

  final finish = Completer<void>();

  @override
  Future<ImportReport> run() async {
    await finish.future;
    return ImportReport([ImportOutcome(units.single.name)], total: 1);
  }
}

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  testWidgets('a cancelled import still says so after a retry', (tester) async {
    await tester.pumpWidget(
      LocalizedApp(
        home: Scaffold(
          body: ImportRunView(
            job: _Job([
              for (final n in ['a.pdf', 'b.pdf', 'c.pdf'])
                ImportUnit(ImportKind.pdf, const [], name: n),
            ]),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    const stopped = 'Stopped before the rest were imported.';
    expect(find.text(stopped), findsOneWidget);
    await tester.tap(find.text('Retry failed'));
    await tester.pumpAndSettle();
    expect(find.text('Retry failed'), findsNothing);
    expect(find.text(stopped), findsOneWidget);
  });

  testWidgets('done under another dialog, it closes itself, not that one', (
    tester,
  ) async {
    final nav = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      LocalizedApp(navigatorKey: nav, home: const Text('home')),
    );
    final job = _Slow();
    ImportReport? report;
    unawaited(
      runImportDialog(
        nav.currentContext!,
        job,
      ).then((r) => report = r, onError: (Object _) {}),
    );
    await tester.pump(const Duration(seconds: 1));
    // Another file's Import Settings.
    unawaited(
      showDialog<void>(
        context: nav.currentContext!,
        builder: (_) => const Dialog(child: Text('settings')),
      ),
    );
    await tester.pump(const Duration(seconds: 1));
    job.finish.complete();
    await tester.pumpAndSettle();
    expect(report?.total, 1);
    expect(find.text('settings'), findsOneWidget);
    expect(find.byType(ImportRunView, skipOffstage: false), findsNothing);
    nav.currentState!.pop();
    await tester.pumpAndSettle();
    expect(find.text('home'), findsOneWidget);
  });

  testWidgets('says how many tunes of a book were left out', (tester) async {
    await tester.pumpWidget(
      LocalizedApp(
        home: Scaffold(body: ImportRunView(job: _Book())),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('book.abc'), findsOneWidget);
    expect(
      find.text('2 tunes couldn’t be read and were left out'),
      findsOneWidget,
    );
    expect(find.text('Every file was added.'), findsNothing);
    expect(find.text('Retry failed'), findsNothing);
  });
}
