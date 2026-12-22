import 'dart:convert';
import 'dart:typed_data';

import 'package:encore_sheets/core/library/library.dart';
import 'package:encore_sheets/features/import/import_options.dart';
import 'package:encore_sheets/features/import/widgets/import_options_dialog.dart';
import 'package:encore_sheets/features/import/widgets/import_values_field.dart';
import 'package:file_selector/file_selector.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/localized_app.dart';

/// Values fields are typed into on a desktop (on a touchscreen they open
/// a picker sheet, see values_field_test.dart).
final _desktop = TargetPlatformVariant.only(TargetPlatform.windows);

XFile _file(String name) =>
    XFile.fromData(Uint8List.fromList([1]), name: name, path: name);

Future<ImportOptions? Function()> _open(
  WidgetTester tester,
  List<XFile> files,
) async {
  tester.view.physicalSize = const Size(1200, 1600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  ImportOptions? result;
  await tester.pumpWidget(
    LocalizedApp(
      home: Builder(
        builder: (context) => Scaffold(
          body: Center(
            child: TextButton(
              onPressed: () async =>
                  result = await askImportOptions(context, files),
              child: const Text('go'),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('go'));
  await tester.pumpAndSettle();
  return () => result;
}

/// Shows the Add to tab (its label counts the groups picked).
Future<void> _addToTab(WidgetTester tester) async {
  await tester.tap(find.textContaining('Add to'));
  await tester.pump();
}

/// Types [text] into the Add-to field labelled [label] and enters it.
Future<void> _typeInto(WidgetTester tester, String label, String text) async {
  final field = find.ancestor(
    of: find.text(label),
    matching: find.byType(ImportValuesField),
  );
  final add = find.descendant(of: field, matching: find.text('Add'));
  await tester.ensureVisible(add);
  await tester.tap(add);
  await tester.pump();
  final input = find.descendant(of: field, matching: find.byType(TextField));
  await tester.enterText(input, text);
  await tester.testTextInput.receiveAction(TextInputAction.done);
  await tester.pump();
}

void main() {
  setUp(() => Library.shared = Library.sample());

  testWidgets('one PDF: title filled from the file, PDF options, '
      'afterwards row', (tester) async {
    final result = await _open(tester, [_file('moonlight_sonata.pdf')]);
    expect(find.text('Import settings'), findsOneWidget);
    expect(find.text('Moonlight Sonata'), findsOneWidget);
    expect(find.text('Use the PDF’s own title'), findsOneWidget);
    expect(find.text('Import 1 file'), findsOneWidget);
    // Afterwards is on the Add to tab.
    expect(find.text('After importing'), findsNothing);
    await _addToTab(tester);
    expect(find.text('After importing'), findsOneWidget);
    expect(find.text('Use the PDF’s own title'), findsNothing);
    await tester.tap(find.text('Titles & pages'));
    await tester.pump();

    // Exact naming refills the untouched title.
    await tester.tap(find.text('Titles from file names'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Exact'));
    await tester.pumpAndSettle();
    expect(find.text('moonlight_sonata'), findsOneWidget);

    await tester.tap(find.text('Import 1 file'));
    await tester.pumpAndSettle();
    expect(result()!.naming, TitleRule.exact);
    // Not typed: the import names it (so the PDF's title can still win).
    expect(result()!.title, '');
  });

  testWidgets("the PDF's own title shows while its switch is on", (
    tester,
  ) async {
    const pdf =
        '%PDF-1.4\n1 0 obj << /Title (Clair de Lune) >> endobj\n'
        'trailer << /Info 1 0 R >>\n%%EOF\n';
    final file = XFile.fromData(
      Uint8List.fromList(latin1.encode(pdf)),
      name: 'track_03.pdf',
      path: 'track_03.pdf',
    );
    final result = await _open(tester, [file]);
    // Read away from the UI.
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 200)),
    );
    await tester.pump();
    expect(find.text('Track 03'), findsOneWidget);

    await tester.tap(find.text('Use the PDF’s own title'));
    await tester.pump();
    expect(find.text('Clair de Lune'), findsOneWidget);
    await tester.tap(find.text('Use the PDF’s own title'));
    await tester.pump();
    expect(find.text('Track 03'), findsOneWidget);

    // A typed title stays, whichever way the switch goes.
    await tester.enterText(find.text('Track 03'), 'Mine');
    await tester.tap(find.text('Use the PDF’s own title'));
    await tester.pump();
    expect(find.text('Mine'), findsOneWidget);
    await tester.tap(find.text('Import 1 file'));
    await tester.pumpAndSettle();
    expect(result()!.title, 'Mine');
    expect(result()!.pdfTitle, isTrue);
  });

  testWidgets('a typed title and tags come back', (tester) async {
    final result = await _open(tester, [_file('a.pdf')]);
    await tester.enterText(find.text('A'), 'My Title');
    await _addToTab(tester);
    final field = find.ancestor(
      of: find.text('Tags'),
      matching: find.byType(ImportValuesField),
    );
    // Like the Metadata popup: Add opens a pill to type in.
    final add = find.descendant(of: field, matching: find.text('Add'));
    await tester.ensureVisible(add);
    await tester.tap(add);
    await tester.pump();
    final tags = find.descendant(of: field, matching: find.byType(TextField));
    await tester.enterText(tags, 'Jazz, Late night');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    await tester.enterText(tags, 'Swing');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    expect(find.text('Late night'), findsOneWidget);
    // A click outside closes the suggestions, which can cover the buttons.
    await tester.tap(find.text('Import settings'));
    await tester.pump();
    await tester.tap(find.text('Import 1 file'));
    await tester.pumpAndSettle();
    expect(result()!.title, 'My Title');
    expect(result()!.groups.tags, ['Jazz', 'Late night', 'Swing']);
  }, variant: _desktop);

  testWidgets('several files: no title or afterwards, count on the button', (
    tester,
  ) async {
    await _open(tester, [
      _file('song_1.jpg'),
      _file('song_2.jpg'),
      _file('b.pdf'),
    ]);
    expect(find.text('Join numbered images'), findsOneWidget);
    expect(find.text('Title'), findsNothing);
    expect(find.text('After importing'), findsNothing);
    expect(find.text('Import 3 files'), findsOneWidget);
  });

  testWidgets('a setlist name no setlist has makes a new setlist', (
    tester,
  ) async {
    final result = await _open(tester, [_file('a.pdf')]);
    final existing = Library.shared.visibleSetlists.first;
    await _addToTab(tester);
    await _typeInto(tester, 'Setlists', '${existing.name}, Encores');
    // The tab counts what's picked.
    expect(find.textContaining('Add to · '), findsOneWidget);
    await tester.tap(find.text('Import 1 file'));
    await tester.pumpAndSettle();
    expect(result()!.groups.setlists, contains(existing.id));
    expect(result()!.groups.newSetlists, ['Encores']);
  }, variant: _desktop);

  testWidgets('the setlist open last in another library is not picked', (
    tester,
  ) async {
    final lib = Library.shared;
    final result = await _open(tester, [_file('a.pdf')]);
    await tester.tap(find.text('Import 1 file'));
    await tester.pumpAndSettle();
    expect(result()!.groups.setlists, [lib.activeSetlistId]);

    final elsewhere = lib.activeSetlist!;
    lib.switchLibrary(lib.addLibrary('Choir').uid);
    lib.activeSetlistId = elsewhere.id;
    expect(lib.visibleSetlists.map((l) => l.id), isNot(contains(elsewhere.id)));
    final again = await _open(tester, [_file('a.pdf')]);
    await tester.tap(find.text('Import 1 file'));
    await tester.pumpAndSettle();
    expect(again()!.groups.setlists, isEmpty);
  });
}
