import 'package:encore_sheets/features/reader/bookmarks/index_import/index_import_dialog.dart';
import 'package:encore_sheets/features/reader/marks/songbook_index.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../../../helpers/localized_app.dart';

/// What the window returned; [_open] until it closes.
const _open = 'open';

/// What scrolls sideways: the table, but not the phone's list.
final _sideways = find.byWidgetPredicate(
  (w) => w is SingleChildScrollView && w.scrollDirection == Axis.horizontal,
);

void main() {
  setUp(() => GoogleFonts.config.allowRuntimeFetching = false);

  Future<Object? Function()> show(
    WidgetTester tester,
    String csv, {
    Size size = const Size(1194, 834),
    TextDirection direction = TextDirection.ltr,
    double text = 1,
    Locale locale = const Locale('en'),
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    Object? result = _open;
    await tester.pumpWidget(
      LocalizedApp(
        locale: locale,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(text)),
          child: Directionality(textDirection: direction, child: child!),
        ),
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () async => result = await showIndexImport(
              context,
              sheet: SongbookSheet.parse(csv),
              pageCount: 30,
              pageView: (page) => Text('PDF $page'),
            ),
            child: const Text('go'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('go'));
    await tester.pumpAndSettle();
    return () => result;
  }

  const csv =
      'Title,Start Page,End Page,Voice\n'
      'Overture,13,16,\n'
      'Comfort ye,17,19,tenor\n'
      'Thus saith,340,,bass\n';

  testWidgets('imports what the table says, and only when pressed', (
    tester,
  ) async {
    final result = await show(tester, csv);
    expect(find.text('Page 340 is past the last page, 30'), findsOneWidget);
    expect(result(), _open);
    await tester.tap(find.text('Import 2 pieces'));
    await tester.pumpAndSettle();
    final rows = result()! as List<IndexRow>;
    expect(
      [for (final r in rows) (r.title, r.start, r.end)],
      [('Overture', 12, 15), ('Comfort ye', 16, 18)],
    );
  });

  testWidgets('shows the end pages it worked out', (tester) async {
    await show(tester, 'Title,Page\nMisty,3\nNardis,8\n');
    expect(find.text('3–7'), findsOneWidget);
    expect(find.text('8–30'), findsOneWidget);
    await tester.tap(find.byIcon(TablerIcons.plus));
    await tester.pump();
    expect(find.text('4–8'), findsOneWidget);
    expect(
      find.text('2 pieces have no end page, so each runs up to the next piece'),
      findsOneWidget,
    );
  });

  testWidgets('shows them in the End column when there is one', (tester) async {
    await show(tester, 'Title,Start,End\nMisty,3,\nNardis,8,9\n');
    expect(find.text('7'), findsOneWidget);
    expect(find.text('3'), findsOneWidget);
  });

  testWidgets('Cancel returns nothing', (tester) async {
    final result = await show(tester, csv);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(result(), isNull);
  });

  testWidgets('the shift moves the pages and the page shown', (tester) async {
    await show(tester, csv);
    expect(find.text('PDF 13'), findsOneWidget);
    for (var i = 0; i < 14; i++) {
      await tester.tap(find.byIcon(TablerIcons.plus));
      await tester.pump();
    }
    expect(find.text('+14'), findsOneWidget);
    expect(find.text('PDF 27'), findsOneWidget);
    expect(find.text('Page 31 is past the last page, 30'), findsOneWidget);
    expect(find.text('Import 1 piece'), findsOneWidget);
  });

  testWidgets('a column menu changes what is read', (tester) async {
    final result = await show(tester, csv);
    await tester.tap(find.text('Skip'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Composer').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('End').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Skip').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Import 2 pieces'));
    await tester.pumpAndSettle();
    final rows = result()! as List<IndexRow>;
    expect((rows[1].composer, rows[1].start, rows[1].end), ('tenor', 16, 29));
  });

  testWidgets('headings off makes the first row a piece', (tester) async {
    await show(tester, 'Title,Page\nMisty,3\n');
    await tester.tap(find.bySemanticsLabel('First row is headings'));
    await tester.pumpAndSettle();
    expect(find.text('No page number'), findsOneWidget);
    expect(find.text('Import 1 piece'), findsOneWidget);
  });

  testWidgets('only the problem rows can be shown', (tester) async {
    await show(tester, csv);
    await tester.tap(find.text('Show only these'));
    await tester.pumpAndSettle();
    expect(find.text('Comfort ye'), findsNothing);
    expect(find.text('Thus saith'), findsOneWidget);
    await tester.tap(find.text('Show all rows'));
    await tester.pumpAndSettle();
    expect(find.text('Comfort ye'), findsOneWidget);
  });

  final big = [
    [for (var c = 0; c < 14; c++) c == 1 ? 'Title' : 'Column $c'].join(','),
    for (var r = 0; r < 800; r++)
      [
        for (var c = 0; c < 14; c++)
          switch (c) {
            0 => r.isEven ? '${r ~/ 40 + 1}' : '500',
            1 => 'A very long title that goes on and on, number $r' * 3,
            _ => 'cell',
          },
      ].map((c) => '"$c"').join(','),
  ].join('\n');

  for (final (size, direction) in [
    (const Size(360, 740), TextDirection.ltr),
    (const Size(320, 640), TextDirection.rtl),
    (const Size(740, 360), TextDirection.ltr),
    (const Size(640, 320), TextDirection.ltr),
    (const Size(820, 1180), TextDirection.ltr),
    (const Size(820, 1180), TextDirection.rtl),
    (const Size(1194, 834), TextDirection.ltr),
    (const Size(800, 360), TextDirection.ltr),
  ]) {
    testWidgets('a big sheet fits ${size.width} × ${size.height} '
        '${direction.name}', (tester) async {
      await show(tester, big, size: size, direction: direction);
      expect(tester.takeException(), isNull);
      if (size.width < 600) return expect(_sideways, findsNothing);
      // The reason stays in sight while the columns scroll across.
      final reason = find.text('Page 500 is past the last page, 30').first;
      final before = tester.getTopLeft(reason).dx;
      final across = tester.widget<SingleChildScrollView>(_sideways);
      across.controller!.jumpTo(700);
      await tester.pump();
      expect(tester.getTopLeft(reason).dx, moreOrLessEquals(before));
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('narrow: a row shows its page, and back', (tester) async {
    await show(tester, csv, size: const Size(360, 740));
    expect(find.text('PDF 17'), findsNothing);
    await tester.tap(find.text('Comfort ye'));
    await tester.pumpAndSettle();
    expect(find.text('PDF 17'), findsOneWidget);
    await tester.tap(find.byIcon(TablerIcons.plus));
    await tester.pump();
    expect(find.text('PDF 18'), findsOneWidget);
    await tester.tap(find.text('Back to the table'));
    await tester.pumpAndSettle();
    expect(find.text('Comfort ye'), findsOneWidget);
  });

  testWidgets('upright phone: title and pages on a line, the rest under it', (
    tester,
  ) async {
    final result = await show(tester, csv, size: const Size(360, 740));
    final title = tester.getCenter(find.text('Comfort ye'));
    expect(tester.getCenter(find.text('pp. 17–19')).dy, title.dy);
    expect(tester.getCenter(find.text('tenor')).dy, greaterThan(title.dy));
    expect(find.text('Page 340 is past the last page, 30'), findsOneWidget);
    // Every column's menu is there, over its heading.
    expect(find.text('Voice'), findsOneWidget);
    await tester.tap(find.text('Skip'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Composer').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(TablerIcons.plus));
    await tester.pump();
    expect(find.text('pp. 18–20'), findsOneWidget);
    await tester.tap(find.text('Import 2 pieces'));
    await tester.pumpAndSettle();
    final rows = result()! as List<IndexRow>;
    expect((rows[1].composer, rows[1].start, rows[1].end), ('tenor', 17, 19));
  });

  testWidgets('upright phone: the end pages it worked out', (tester) async {
    await show(
      tester,
      'Title,Page\nMisty,3\nNardis,30\n',
      size: const Size(360, 740),
    );
    expect(find.text('pp. 3–29'), findsOneWidget);
    expect(find.text('p. 30'), findsOneWidget);
  });

  for (final size in const [Size(320, 640), Size(640, 320)]) {
    testWidgets('fits ${size.width} × ${size.height} in German, large text', (
      tester,
    ) async {
      await show(
        tester,
        csv,
        size: size,
        text: 1.3,
        locale: const Locale('de'),
      );
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('sideways phone: the window scrolls to Import', (tester) async {
    final result = await show(tester, csv, size: const Size(640, 320));
    final button = find.text('Import 2 pieces');
    // By the window beside the table, wherever that is.
    await tester.dragFrom(
      tester.getCenter(find.text('Check the index')),
      const Offset(0, -80),
    );
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      button,
      60,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(result(), isA<List<IndexRow>>());
  });
}
