import 'dart:typed_data';

import 'package:encore_sheets/features/import/imslp/imslp_api.dart';
import 'package:encore_sheets/features/import/imslp/imslp_models.dart';
import 'package:encore_sheets/features/import/imslp/imslp_page.dart';
import 'package:encore_sheets/features/import/imslp/widgets/imslp_dialog.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../../../helpers/localized_app.dart';
import 'imslp_fixture.dart';

class _FakeApi implements ImslpApi {
  final searched = <String>[];
  bool fail = false;

  @override
  Future<List<ImslpHit>> search(String query) async {
    searched.add(query);
    if (fail) throw const ImslpError(offline: true);
    return const [
      ImslpHit('Little Suite, Op.7 (Doe, Jane)'),
      ImslpHit('Evening Song (Doe, Jane)'),
    ];
  }

  @override
  Future<ImslpWork> work(String page) async =>
      parseImslpWork(page, imslpWorkHtml);
}

final _pdf = Uint8List.fromList('%PDF-1.4 test'.codeUnits);

/// Opens the popup over a button; [picked] gets what it returns.
Future<void> _open(
  WidgetTester tester,
  ImslpApi api,
  void Function(ImslpPick?) picked, {
  List<int>? downloads,
}) async {
  tester.view.physicalSize = const Size(1200, 900);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    LocalizedApp(
      home: Builder(
        builder: (context) => Scaffold(
          body: Center(
            child: TextButton(
              onPressed: () async => picked(
                await browseImslp(
                  context,
                  api: api,
                  download: (index, onPdf) {
                    downloads?.add(index);
                    return TextButton(
                      onPressed: () => onPdf(_pdf),
                      child: const Text('fake download'),
                    );
                  },
                ),
              ),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
}

void main() {
  setUp(() => GoogleFonts.config.allowRuntimeFetching = false);

  testWidgets('search, open a work, pick a file, confirm and import', (
    tester,
  ) async {
    final api = _FakeApi();
    final downloads = <int>[];
    ImslpPick? pick;
    await _open(tester, api, (p) => pick = p, downloads: downloads);

    expect(find.text('IMSLP'), findsOneWidget);
    expect(find.textContaining('Petrucci Music Library'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'little suite');
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pumpAndSettle();
    expect(api.searched, ['little suite']);
    expect(find.text('Jane Doe'), findsNWidgets(2));

    await tester.tap(find.text('Little Suite, Op.7'));
    await tester.pumpAndSettle();
    // The work page: facts, and the full scores first.
    expect(find.text('Jane Doe · Op.7 · 1888'), findsOneWidget);
    expect(find.text('Complete Score'), findsNWidgets(2));
    expect(find.text('Not free everywhere'), findsOneWidget);

    await tester.tap(find.text('Parts  2'));
    await tester.pumpAndSettle();
    expect(find.text('Violin'), findsOneWidget);
    expect(find.text('Creative Commons'), findsNWidgets(2));

    await tester.tap(find.text('Full score  2'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Complete Score').first);
    await tester.pumpAndSettle();

    // The confirm step, filled in from the work page.
    expect(find.text('Import'), findsWidgets);
    expect(
      find.widgetWithText(TextField, 'Little Suite, Op.7'),
      findsOneWidget,
    );
    expect(find.widgetWithText(TextField, 'Jane Doe'), findsOneWidget);
    expect(find.widgetWithText(TextField, 'B♭ minor'), findsOneWidget);
    expect(find.widgetWithText(TextField, 'Romantic'), findsOneWidget);
    expect(find.text('Violin'), findsOneWidget);
    expect(find.text('Cello'), findsOneWidget);
    expect(
      find.text('IMSLP #1,001 · Complete Score · First edition · 13 pages'),
      findsOneWidget,
    );

    await tester.enterText(
      find.widgetWithText(TextField, 'Little Suite, Op.7'),
      'Suite',
    );
    // Drop a tag, add one.
    await tester.tap(find.byTooltip('Remove').at(1));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextField, 'Add a tag'), 'Duo');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();

    await tester.tap(find.text('Import').last);
    await tester.pumpAndSettle();
    expect(find.text('Download from IMSLP'), findsOneWidget);
    expect(downloads, [1001]);

    await tester.tap(find.text('fake download'));
    await tester.pumpAndSettle();
    expect(pick, isNotNull);
    expect(pick!.pdf, _pdf);
    expect(pick!.fileName, 'IMSLP1001.pdf');
    expect(pick!.title, 'Suite');
    expect(pick!.composer, 'Jane Doe');
    expect(pick!.key, 'B♭ minor');
    expect(pick!.period, 'Romantic');
    expect(pick!.tags, ['Violin', 'IMSLP', 'Duo']);
  });

  testWidgets('back walks the steps; close returns nothing', (tester) async {
    final api = _FakeApi();
    var closed = false;
    await _open(tester, api, (p) => closed = p == null);
    await tester.enterText(find.byType(TextField), 'suite');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Little Suite, Op.7'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    expect(find.text('Evening Song'), findsOneWidget);
    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();
    expect(closed, isTrue);
  });

  testWidgets('a failed search offers to try again', (tester) async {
    final api = _FakeApi()..fail = true;
    await _open(tester, api, (_) {});
    await tester.enterText(find.byType(TextField), 'suite');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    expect(
      find.text('Couldn’t reach IMSLP. Check your connection.'),
      findsOneWidget,
    );
    api.fail = false;
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(find.text('Evening Song'), findsOneWidget);
  });
}
