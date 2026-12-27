import 'dart:async';

import 'package:encore_sheets/core/library/library.dart';
import 'package:encore_sheets/core/models/music_library.dart';
import 'package:encore_sheets/features/library/categories/category_value_row.dart';
import 'package:encore_sheets/features/library/categories/fields_dialog.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/localized_app.dart';

const _my = MusicLibrary.starterUid;

Future<void> _pump(WidgetTester tester, Size size, {String? pick}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    LocalizedApp(
      home: Scaffold(
        body: FieldsPanel(libraryUid: _my, pick: pick),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);
  setUp(() => Library.shared = Library.sample());

  testWidgets('a new category is picked, and values are added to it', (
    tester,
  ) async {
    await _pump(tester, const Size(1100, 800));
    expect(find.textContaining('No categories yet'), findsOneWidget);

    await tester.tap(find.text('New category'));
    await tester.pumpAndSettle();
    final c = Library.shared.categoriesOf(_my).single;
    expect(c.name, 'New category');

    await tester.enterText(find.byType(TextField).first, 'Instrument');
    await tester.enterText(find.byType(TextField).last, 'Violin');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    final now = Library.shared.categoriesOf(_my).single;
    expect(now.name, 'Instrument');
    expect(now.values, ['Violin']);
    expect(find.text('Instrument'), findsWidgets);
    expect(find.text('no scores'), findsOneWidget);

    await tester.tap(find.text('One value'));
    await tester.pumpAndSettle();
    expect(Library.shared.categoriesOf(_my).single.single, isTrue);
  });

  testWidgets('narrow, a picked category shows in place of the list', (
    tester,
  ) async {
    final lib = Library.shared;
    lib
      ..addCategory(_my, 'Instrument')
      ..addCategory(_my, 'Age group');
    await _pump(tester, const Size(420, 800));
    expect(find.text('Color'.toUpperCase()), findsNothing);

    await tester.tap(find.text('Age group'));
    await tester.pumpAndSettle();
    expect(find.text('COLOR'), findsOneWidget);
    expect(find.text('Instrument'), findsNothing);

    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    expect(find.text('Instrument'), findsOneWidget);
  });

  testWidgets('opens on a category, or on a new one that goes if unused', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(420, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final lib = Library.shared..addCategory(_my, 'Instrument');
    final age = lib.addCategory(_my, 'Age group')!.uid;
    late BuildContext context;
    await tester.pumpWidget(
      LocalizedApp(
        home: Builder(
          builder: (c) {
            context = c;
            return const Scaffold();
          },
        ),
      ),
    );
    Future<void> open({String? pick, bool startNew = false}) async {
      unawaited(showFieldsDialog(context, _my, pick: pick, startNew: startNew));
      await tester.pumpAndSettle();
    }

    Future<List<String>> close() async {
      await tester.tap(find.byTooltip('Close'));
      await tester.pumpAndSettle();
      return [for (final c in lib.categoriesOf(_my)) c.name];
    }

    await open(pick: age);
    expect(find.widgetWithText(TextField, 'Age group'), findsOneWidget);
    await close();

    await open(startNew: true);
    expect(find.widgetWithText(TextField, 'New category'), findsOneWidget);
    expect(await close(), ['Instrument', 'Age group']);

    await open(startNew: true);
    await tester.enterText(find.byType(TextField).first, 'Level');
    expect(await close(), ['Instrument', 'Age group', 'Level']);
  });

  testWidgets('deleting a category asks first', (tester) async {
    final uid = Library.shared.addCategory(_my, 'Instrument')!.uid;
    await _pump(tester, const Size(1100, 800), pick: uid);
    await tester.tap(find.text('Delete category'));
    await tester.pumpAndSettle();
    expect(find.text('Delete “Instrument”?'), findsOneWidget);
    await tester.tap(find.text('Delete').last);
    await tester.pumpAndSettle();
    expect(Library.shared.categoriesOf(_my), isEmpty);
    // Back to the first field.
    expect(find.text('Select to merge'), findsOneWidget);
  });

  testWidgets("a rename not entered yet, then the row's menu", (tester) async {
    final lib = Library.shared;
    final a = lib.addCategory(_my, 'Instrument')!;
    for (final v in ['Violin', 'Cello', 'Flute']) {
      lib.addCategoryValue(_my, a.uid, v);
    }
    await _pump(tester, const Size(1100, 800), pick: a.uid);
    List<String> values() => lib.categoriesOf(_my).single.values;
    Future<void> menu(String of, String pick, PointerDeviceKind kind) async {
      final row = find.ancestor(
        of: find.widgetWithText(TextField, of),
        matching: find.byType(CategoryValueRow),
      );
      await tester.tap(
        find.descendant(of: row, matching: find.byTooltip('Value options')),
        kind: kind,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text(pick));
      await tester.pumpAndSettle();
    }

    await tester.enterText(find.widgetWithText(TextField, 'Violin'), 'Viola');
    await menu('Viola', 'Delete value', PointerDeviceKind.touch);
    expect(values(), ['Cello', 'Flute']);

    await tester.enterText(find.widgetWithText(TextField, 'Cello'), 'Bass');
    await menu('Bass', 'Merge into Flute', PointerDeviceKind.mouse);
    expect(values(), ['Flute']);

    // The old name again is a value of its own, also moved.
    lib
      ..addCategoryValue(_my, a.uid, 'Cello')
      ..moveCategoryValue(_my, a.uid, 1, 0);
    await tester.pumpAndSettle();
    expect(values(), ['Cello', 'Flute']);
    expect(find.widgetWithText(TextField, 'Cello'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 10));
  });

  testWidgets('names typed are kept when another category is picked', (
    tester,
  ) async {
    final lib = Library.shared;
    final a = lib.addCategory(_my, 'Instrument')!;
    lib
      ..addCategoryValue(_my, a.uid, 'Violin')
      ..addCategoryValue(_my, a.uid, 'Cello')
      ..addCategory(_my, 'Age group');
    await _pump(tester, const Size(1100, 800));
    Future<void> type(String was, String to) async {
      await tester.tap(find.text('Instrument').first);
      await tester.pumpAndSettle();
      await tester.enterText(find.widgetWithText(TextField, was), to);
      await tester.tap(find.text('Age group').first);
      await tester.pumpAndSettle();
    }

    await type('Violin', 'Viola');
    expect(lib.categoriesOf(_my).first.values, ['Viola', 'Cello']);
    // That would merge the two, which asks first: dropped.
    await type('Viola', 'cello');
    expect(lib.categoriesOf(_my).first.values, ['Viola', 'Cello']);
    await type('Instrument', 'Strings');
    expect(lib.categoriesOf(_my).first.name, 'Strings');
  });
}
