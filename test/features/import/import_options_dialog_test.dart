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

void main() {
  setUp(() => Library.shared = Library.sample());

  testWidgets('one PDF: title filled from the file, PDF options, '
      'afterwards row', (tester) async {
    final result = await _open(tester, [_file('moonlight_sonata.pdf')]);
    expect(find.text('Import settings'), findsOneWidget);
    expect(find.text('Moonlight Sonata'), findsOneWidget);
    expect(find.text('Use the PDF’s own title'), findsOneWidget);
    expect(find.text('After importing'), findsOneWidget);
    expect(find.text('Import 1 file'), findsOneWidget);

    // Exact naming refills the untouched title.
    await tester.tap(find.text('Titles from file names'));
    await tester.pump();
    expect(find.text('moonlight_sonata'), findsOneWidget);

    await tester.tap(find.text('Import 1 file'));
    await tester.pumpAndSettle();
    expect(result()!.naming, TitleRule.exact);
    // Not typed: the import names it (so the PDF's title can still win).
    expect(result()!.title, '');
  });

  testWidgets('a typed title and tags come back', (tester) async {
    final result = await _open(tester, [_file('a.pdf')]);
    await tester.enterText(find.text('A'), 'My Title');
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
}
