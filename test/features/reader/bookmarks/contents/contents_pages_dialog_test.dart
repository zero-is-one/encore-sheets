import 'dart:async';

import 'package:encore_sheets/core/unsaved_work.dart';
import 'package:encore_sheets/features/reader/bookmarks/contents/contents_pages_dialog.dart';
import 'package:encore_sheets/features/reader/bookmarks/index_import/index_import_dialog.dart';
import 'package:encore_sheets/features/reader/marks/songbook_index.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../helpers/localized_app.dart';

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  Future<void> open(
    WidgetTester tester,
    Future<void> Function(BuildContext) show, {
    Size size = const Size(1194, 834),
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      LocalizedApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => show(context),
            child: const Text('go'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('go'));
    await tester.pumpAndSettle();
  }

  for (final size in const [Size(1194, 834), Size(834, 1194), Size(400, 800)]) {
    testWidgets('reads the pages picked, in order, at $size', (tester) async {
      ContentsRows? rows;
      final read = <int>[];
      await open(tester, size: size, (context) async {
        rows = await showContentsPages(
          context,
          pageCount: 30,
          pageView: (page) => Text('PDF $page'),
          readPage: (page) async {
            read.add(page);
            return page == 1
                ? const []
                : [
                    ['Song $page', '${page * 10}'],
                  ];
          },
          readPhoto: (_) async => const [],
        );
      });
      // A page with nothing on it says so, and another can be picked.
      await tester.tap(find.text('PDF 1'));
      await tester.pump();
      await tester.tap(find.text('Read 1 page'));
      await tester.pumpAndSettle();
      expect(find.textContaining('No titles could be read'), findsOneWidget);

      for (final page in [1, 3, 2]) {
        await tester.dragUntilVisible(
          find.text('PDF $page'),
          find.byType(GridView),
          Offset(0, page == 3 ? -60 : 60),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('PDF $page'));
        await tester.pumpAndSettle();
      }
      await tester.tap(find.text('Read 2 pages'));
      await tester.pumpAndSettle();
      expect(read, [1, 2, 3]);
      expect(rows, [
        ['Song 2', '20'],
        ['Song 3', '30'],
      ]);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('a misread title and page are typed over in the check window', (
    tester,
  ) async {
    List<IndexRow>? pieces;
    await open(tester, (context) async {
      pieces = await showIndexImport(
        context,
        sheet: SongbookSheet.of(const [
          ['Mistv', '338'],
          ['Caravan', '14'],
        ]),
        pageCount: 30,
        pageView: (page) => Text('PDF $page'),
        editable: true,
      );
    });
    await tester.tap(find.text('Mistv'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextField, 'Title'), 'Misty');
    await tester.enterText(
      find.widgetWithText(TextField, 'Page in the book'),
      '8',
    );
    await tester.pumpAndSettle();
    expect(find.text('PDF 8'), findsOneWidget);
    await tester.tap(find.text('Import 2 pieces'));
    await tester.pumpAndSettle();
    expect(
      [for (final p in pieces!) (p.title, p.start, p.end)],
      [('Misty', 7, 12), ('Caravan', 13, 29)],
    );
  });

  for (final (size, keyboard) in const [
    (Size(1194, 834), 400.0),
    (Size(834, 1194), 340.0),
    (Size(400, 800), 300.0),
  ]) {
    testWidgets('a title keeps the keyboard it brings up at $size', (
      tester,
    ) async {
      await open(tester, size: size, (context) async {
        await showIndexImport(
          context,
          sheet: SongbookSheet.of(const [
            ['Mistv', '3'],
            ['Caravan', '14'],
          ]),
          pageCount: 30,
          pageView: (page) => Text('PDF $page'),
          editable: true,
        );
      });
      // The row, not the same words over a column.
      await tester.tap(find.text('Mistv').last);
      await tester.pumpAndSettle();
      final title = find.widgetWithText(TextField, 'Title');
      await tester.tap(title);
      await tester.pump();
      tester.view.viewInsets = FakeViewPadding(bottom: keyboard);
      await tester.pumpAndSettle();
      expect(tester.testTextInput.hasAnyClients, isTrue);
      final field = tester.state<EditableTextState>(
        find.descendant(of: title, matching: find.byType(EditableText)),
      );
      expect(field.widget.focusNode.hasFocus, isTrue);
      expect(tester.getRect(title).bottom, lessThan(size.height - keyboard));
      tester.testTextInput.enterText('Misty');
      await tester.pumpAndSettle();
      tester.view.viewInsets = FakeViewPadding.zero;
      await tester.pumpAndSettle();
      expect(find.text('Misty'), findsWidgets);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('reading that ends under another window closes its own', (
    tester,
  ) async {
    ContentsRows? rows;
    final read = Completer<ContentsRows>();
    await open(tester, (context) async {
      rows = await showContentsPages(
        context,
        pageCount: 3,
        pageView: (page) => Text('PDF $page'),
        readPage: (_) => read.future,
        readPhoto: (_) async => const [],
      );
    });
    await tester.tap(find.text('PDF 1'));
    await tester.pump();
    await tester.tap(find.text('Read 1 page'));
    await tester.pump();
    // A file sent to the app.
    unawaited(
      showDialog<void>(
        context: tester.element(find.byType(ContentsPagesView)),
        builder: (_) => const Text('A file came'),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    read.complete([
      ['Misty', '8'],
    ]);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(rows, [
      ['Misty', '8'],
    ]);
    expect(find.text('A file came'), findsOneWidget);
    expect(find.byType(ContentsPagesView), findsNothing);
  });

  testWidgets('a link asks before it takes corrections away', (tester) async {
    await open(tester, (context) async {
      await showIndexImport(
        context,
        sheet: SongbookSheet.of(const [
          ['Mistv', '3'],
          ['Caravan', '14'],
        ]),
        pageCount: 30,
        pageView: (page) => Text('PDF $page'),
        editable: true,
      );
    });
    // Nothing to lose yet.
    expect(UnsavedWork.save(), isNull);
    await tester.enterText(find.widgetWithText(TextField, 'Title'), 'Misty');
    await tester.pumpAndSettle();
    for (final (answer, goes) in [('Keep editing', false), ('Discard', true)]) {
      final asking = UnsavedWork.save();
      expect(asking, isNotNull);
      await tester.pumpAndSettle();
      await tester.tap(find.text(answer));
      await tester.pumpAndSettle();
      expect(await asking, goes);
      expect(
        find.byType(IndexImportView),
        goes ? findsNothing : findsOneWidget,
      );
    }
    expect(UnsavedWork.save(), isNull);
  });
}
