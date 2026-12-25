import 'dart:typed_data';

import 'package:encore_sheets/features/import/paper/own_papers.dart';
import 'package:encore_sheets/features/import/paper/widgets/paper_dialog.dart';
import 'package:encore_sheets/features/import/paper/widgets/paper_picture.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';

import '../../../helpers/localized_app.dart';

/// Opens the window in an app window of [size]; returns where its answer
/// lands.
Future<List<BlankPages?>> _open(
  WidgetTester tester, {
  Size size = const Size(1200, 800),
  bool insert = false,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final answers = <BlankPages?>[];
  await tester.pumpWidget(
    LocalizedApp(
      home: Builder(
        builder: (context) => TextButton(
          onPressed: () async => answers.add(
            await askBlankPages(
              context,
              insert: insert,
              pick: () async => (
                name: 'Studio lesson sheet',
                bytes: Uint8List.fromList([1, 2, 3]),
                pages: 2,
              ),
            ),
          ),
          child: const Text('open'),
        ),
      ),
    ),
  );
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
  return answers;
}

Future<void> _tap(WidgetTester tester, Finder what) async {
  await tester.ensureVisible(what);
  await tester.pumpAndSettle();
  await tester.tap(what);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
}

/// Lets the toast go, so no timer is left behind.
Future<void> _toastGone(WidgetTester tester) =>
    tester.pump(const Duration(seconds: 8));

String _title(WidgetTester tester) =>
    tester.widget<TextField>(find.byType(TextField)).controller!.text;

String _pages(WidgetTester tester) =>
    tester.widget<Text>(find.byKey(const ValueKey('paper-pages'))).data!;

void main() {
  setUpAll(() async {
    GoogleFonts.config.allowRuntimeFetching = false;
    await initializeDateFormatting();
  });

  setUp(() => OwnPapers.shared.reload());

  testWidgets('makes a score of the chosen paper, title and pages', (
    tester,
  ) async {
    final answers = await _open(tester);
    expect(find.text('Blank templates'), findsOneWidget);
    expect(_title(tester), 'Staff paper');
    expect(_pages(tester), '2');

    await _tap(tester, find.text('Grand staff'));
    expect(_title(tester), 'Grand staff');
    await _tap(tester, find.text('4'));
    await _tap(tester, find.byTooltip('One page more'));
    expect(_pages(tester), '5');

    // A typed title stays when another paper is chosen.
    await tester.enterText(find.byType(TextField), 'Harmony homework');
    await _tap(tester, find.text('Guitar tab'));
    expect(_title(tester), 'Harmony homework');

    await _tap(tester, find.text('Make score'));
    await tester.pumpAndSettle();
    final made = answers.single!;
    expect(made.title, 'Harmony homework');
    expect(made.paper, 'Guitar tab');
    expect(made.pages, 5);
    expect(String.fromCharCodes(made.pdf.take(5)), '%PDF-');
    expect(find.text('Blank templates'), findsNothing);
    expect(OwnPapers.shared.lastUsed.key, 'tab');
  });

  testWidgets('starts on the paper used last; an empty title is its name', (
    tester,
  ) async {
    final answers = await _open(tester);
    await _tap(tester, find.text('Lead sheet'));
    await tester.enterText(find.byType(TextField), '  ');
    await _tap(tester, find.text('Make score'));
    await tester.pumpAndSettle();
    expect(answers.single!.title, 'Lead sheet');

    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(_title(tester), 'Lead sheet');
  });

  testWidgets('never goes under one page', (tester) async {
    await _open(tester);
    await _tap(tester, find.byTooltip('One page fewer'));
    expect(_pages(tester), '1');
    await _tap(tester, find.byTooltip('One page fewer'));
    expect(_pages(tester), '1');
  });

  testWidgets('a PDF becomes a paper: added, renamed, removed, undone', (
    tester,
  ) async {
    await _open(tester);
    await _tap(tester, find.text('Add your PDF'));
    await tester.pump();
    expect(
      find.text('“Studio lesson sheet” is now one of your papers'),
      findsOneWidget,
    );
    expect(_title(tester), 'Studio lesson sheet');
    expect(find.textContaining('2 pages · Added'), findsOneWidget);
    await _toastGone(tester);

    await _tap(tester, find.byTooltip('Options for Studio lesson sheet'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Rename'));
    await tester.pumpAndSettle();
    expect(find.text('Name this paper'), findsOneWidget);
    await tester.enterText(find.byType(TextField).last, 'Theory sheet');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(OwnPapers.shared.items.single.name, 'Theory sheet');
    expect(_title(tester), 'Theory sheet');

    await _tap(tester, find.byTooltip('Options for Theory sheet'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Remove'));
    await tester.pumpAndSettle();
    expect(OwnPapers.shared.items, isEmpty);
    expect(_title(tester), 'Staff paper');
    expect(
      find.text('Removed “Theory sheet”. Scores made from it stay.'),
      findsOneWidget,
    );

    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(OwnPapers.shared.items.single.name, 'Theory sheet');
    expect(OwnPapers.shared.gone, isEmpty);
    expect(_title(tester), 'Theory sheet');
  });

  testWidgets('inserting asks for no title', (tester) async {
    final answers = await _open(tester, insert: true);
    expect(find.text('Insert blank pages'), findsOneWidget);
    expect(find.byType(TextField), findsNothing);
    expect(find.text('Insert 2 pages'), findsOneWidget);
    await _tap(tester, find.byTooltip('One page fewer'));
    await _tap(tester, find.text('Insert 1 page'));
    await tester.pumpAndSettle();
    expect(answers.single!.pages, 1);
  });

  // Tablet landscape and portrait, a small desktop window, a phone, and
  // what's left over a keyboard. Overflow fails the test.
  for (final size in const [
    Size(1200, 800),
    Size(820, 1180),
    Size(800, 1180),
    Size(900, 420),
    Size(600, 480),
    Size(360, 640),
  ]) {
    testWidgets('fits ${size.width} × ${size.height}', (tester) async {
      await _open(tester, size: size);
      final large = size.width >= PaperDialog.wideFrom && size.height > 450;
      expect(find.byType(PaperPicture), findsNWidgets(large ? 5 : 4));
      final screen = Offset.zero & size;
      for (final what in ['Make score', 'Blank templates']) {
        final r = tester.getRect(find.text(what));
        expect(screen.contains(r.topLeft), isTrue, reason: what);
        expect(screen.contains(r.bottomRight), isTrue, reason: what);
      }
      await _tap(tester, find.text('Lead sheet'));
      expect(_title(tester), 'Lead sheet');
      await _tap(tester, find.text('8'));
      expect(_pages(tester), '8');
    });

    testWidgets('fits ${size.width} × ${size.height} over a keyboard', (
      tester,
    ) async {
      await _open(tester, size: size);
      await tester.ensureVisible(find.byType(TextField));
      await tester.pumpAndSettle();
      await tester.showKeyboard(find.byType(TextField));
      tester.view.viewInsets = FakeViewPadding(bottom: size.height * 0.4);
      await tester.pumpAndSettle();
      // Still the same field, with its focus.
      final field = tester.state<EditableTextState>(find.byType(EditableText));
      expect(field.widget.focusNode.hasFocus, isTrue);
    });
  }
}
